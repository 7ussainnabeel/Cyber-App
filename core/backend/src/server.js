import http from 'node:http';
import crypto from 'node:crypto';
import { createPool } from './db.js';
import { hashPassword, signToken, verifyPassword, verifyToken } from './auth.js';

const PORT = Number(process.env.PORT || 3000);
const MAX_BODY_BYTES = 1024 * 1024; // 1 MiB
const JWT_SECRET = process.env.JWT_SECRET || crypto.randomBytes(32).toString('hex');
if (!process.env.JWT_SECRET) {
  console.warn('[WARN] JWT_SECRET not set; using ephemeral secret for this process.');
}

const pool = createPool();

class HttpError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

function sendJson(res, status, data) {
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Headers': 'Content-Type, Authorization',
    'Access-Control-Allow-Methods': 'GET, POST, PUT, DELETE, OPTIONS',
  });
  res.end(JSON.stringify(data));
}

async function readBody(req) {
  const chunks = [];
  let totalBytes = 0;
  for await (const chunk of req) {
    totalBytes += chunk.length;
    if (totalBytes > MAX_BODY_BYTES) {
      throw new HttpError(413, 'Payload too large');
    }
    chunks.push(chunk);
  }
  const raw = Buffer.concat(chunks).toString('utf8');
  if (!raw) return {};
  try {
    return JSON.parse(raw);
  } catch {
    throw new HttpError(400, 'Invalid JSON body');
  }
}

function authenticate(req) {
  const auth = req.headers.authorization || '';
  if (!auth.startsWith('Bearer ')) return null;
  return verifyToken(auth.slice(7), JWT_SECRET);
}

async function audit(actorId, action, entityTable, entityId = null, details = {}) {
  await pool.query(
    'INSERT INTO audit_logs (actor_user_id, action, entity_table, entity_id, details) VALUES ($1, $2, $3, $4, $5)',
    [actorId, action, entityTable, entityId, JSON.stringify(details)],
  );
}

const server = http.createServer(async (req, res) => {
  if (req.method === 'OPTIONS') return sendJson(res, 204, {});

  const url = new URL(req.url || '/', `http://${req.headers.host || 'localhost'}`);
  const path = url.pathname;

  try {
    if (req.method === 'GET' && path === '/health') {
      await pool.query('SELECT 1');
      return sendJson(res, 200, { status: 'ok', database: 'connected' });
    }

    if (req.method === 'POST' && path === '/api/v1/auth/register') {
      const { username, email, displayName, password } = await readBody(req);
      if (!username || !email || !password) {
        return sendJson(res, 400, { error: 'username, email, and password are required' });
      }
      const pwHash = hashPassword(password);
      const client = await pool.connect();
      try {
        await client.query('BEGIN');
        const result = await client.query(
          `INSERT INTO users (username, email, display_name, password_hash)
           VALUES ($1, $2, $3, $4)
           RETURNING id, username, email, display_name`,
          [username, email, displayName || username, pwHash],
        );
        const user = result.rows[0];
        await client.query(
          `INSERT INTO user_roles (user_id, role_id)
           SELECT $1, id FROM roles WHERE name = 'viewer'
           ON CONFLICT DO NOTHING`,
          [user.id],
        );
        await client.query('COMMIT');
        await audit(user.id, 'register', 'users', user.id);
        const token = signToken({ sub: user.id, username: user.username, role: 'viewer' }, JWT_SECRET);
        return sendJson(res, 201, { user, token });
      } catch (err) {
        await client.query('ROLLBACK');
        if (err.code === '23505') {
          return sendJson(res, 409, { error: 'Username or email already exists' });
        }
        throw err;
      } finally {
        client.release();
      }
    }

    if (req.method === 'POST' && path === '/api/v1/auth/login') {
      const { username, password } = await readBody(req);
      if (!username || !password) {
        return sendJson(res, 400, { error: 'username and password are required' });
      }
      const result = await pool.query(
        `SELECT u.id, u.username, u.email, u.password_hash,
                COALESCE(array_agg(r.name) FILTER (WHERE r.name IS NOT NULL), '{}') AS roles
         FROM users u
         LEFT JOIN user_roles ur ON ur.user_id = u.id
         LEFT JOIN roles r ON r.id = ur.role_id
         WHERE u.username = $1 AND u.is_active = TRUE
         GROUP BY u.id`,
        [username],
      );
      const user = result.rows[0];
      if (!user || !verifyPassword(password, user.password_hash)) {
        return sendJson(res, 401, { error: 'Invalid credentials' });
      }
      const primaryRole = user.roles[0] || 'viewer';
      const token = signToken({ sub: user.id, username: user.username, role: primaryRole }, JWT_SECRET);
      await audit(user.id, 'login', 'users', user.id);
      return sendJson(res, 200, {
        token,
        user: { id: user.id, username: user.username, email: user.email, roles: user.roles },
      });
    }

    // Protected routes
    const claims = authenticate(req);
    if (!claims) return sendJson(res, 401, { error: 'Unauthorized' });

    if (req.method === 'GET' && path === '/api/v1/services') {
      const { rows } = await pool.query('SELECT * FROM services ORDER BY category, name');
      return sendJson(res, 200, { items: rows });
    }

    if (req.method === 'GET' && path === '/api/v1/assets') {
      const { rows } = await pool.query('SELECT * FROM assets ORDER BY updated_at DESC');
      return sendJson(res, 200, { items: rows });
    }

    if (req.method === 'POST' && path === '/api/v1/assets') {
      const { assetTag, name, assetType, metadata } = await readBody(req);
      if (!assetTag || !name || !assetType) {
        return sendJson(res, 400, { error: 'assetTag, name, assetType required' });
      }
      try {
        const { rows } = await pool.query(
          `INSERT INTO assets (asset_tag, name, asset_type, owner_user_id, metadata)
           VALUES ($1, $2, $3, $4, $5) RETURNING *`,
          [assetTag, name, assetType, claims.sub, JSON.stringify(metadata || {})],
        );
        await audit(claims.sub, 'create', 'assets', rows[0].id);
        return sendJson(res, 201, { item: rows[0] });
      } catch (err) {
        if (err.code === '23505') return sendJson(res, 409, { error: 'Asset tag already exists' });
        throw err;
      }
    }

    if (req.method === 'GET' && path === '/api/v1/work-items') {
      const { rows } = await pool.query('SELECT * FROM work_items ORDER BY updated_at DESC');
      return sendJson(res, 200, { items: rows });
    }

    if (req.method === 'POST' && path === '/api/v1/work-items') {
      const { itemType, title, description, priority } = await readBody(req);
      if (!itemType || !title) return sendJson(res, 400, { error: 'itemType and title required' });
      const { rows } = await pool.query(
        `INSERT INTO work_items (item_type, title, description, priority, reporter_id)
         VALUES ($1, $2, $3, $4, $5) RETURNING *`,
        [itemType, title, description || '', priority || 'medium', claims.sub],
      );
      await audit(claims.sub, 'create', 'work_items', rows[0].id);
      return sendJson(res, 201, { item: rows[0] });
    }

    if (req.method === 'GET' && path === '/api/v1/security/findings') {
      const { rows } = await pool.query('SELECT * FROM security_findings ORDER BY detected_at DESC');
      return sendJson(res, 200, { items: rows });
    }

    if (req.method === 'POST' && path === '/api/v1/security/findings') {
      const { sourceEngine, severity, title, description, cveId } = await readBody(req);
      if (!sourceEngine || !severity || !title) {
        return sendJson(res, 400, { error: 'sourceEngine, severity, title required' });
      }
      const { rows } = await pool.query(
        `INSERT INTO security_findings (source_engine, severity, title, description, cve_id)
         VALUES ($1, $2, $3, $4, $5) RETURNING *`,
        [sourceEngine, severity, title, description || '', cveId || null],
      );
      await audit(claims.sub, 'create', 'security_findings', rows[0].id);
      return sendJson(res, 201, { item: rows[0] });
    }

    if (req.method === 'GET' && path === '/api/v1/knowledge') {
      const { rows } = await pool.query('SELECT * FROM knowledge_items ORDER BY updated_at DESC');
      return sendJson(res, 200, { items: rows });
    }

    if (req.method === 'POST' && path === '/api/v1/sync/push') {
      const { deviceId, mutations } = await readBody(req);
      if (!deviceId || !Array.isArray(mutations)) {
        return sendJson(res, 400, { error: 'deviceId and mutations[] required' });
      }
      const client = await pool.connect();
      try {
        await client.query('BEGIN');
        for (const m of mutations) {
          if (!m || !m.entityTable || m.entityId == null || !m.operation) {
            throw new HttpError(400, 'Each mutation requires entityTable, entityId, and operation');
          }
          await client.query(
            `INSERT INTO sync_outbox (device_id, entity_table, entity_id, operation, payload, synced)
             VALUES ($1, $2, $3, $4, $5, TRUE)`,
            [deviceId, m.entityTable, String(m.entityId), m.operation, JSON.stringify(m.payload || {})],
          );
        }
        await client.query('COMMIT');
      } catch (err) {
        await client.query('ROLLBACK');
        throw err;
      } finally {
        client.release();
      }
      await audit(claims.sub, 'sync_push', 'sync_outbox', deviceId, { count: mutations.length });
      return sendJson(res, 200, { accepted: mutations.length });
    }

    if (req.method === 'GET' && path === '/api/v1/sync/pull') {
      const sinceId = Number(url.searchParams.get('sinceId') || 0);
      const { rows } = await pool.query(
        'SELECT id, device_id, entity_table, entity_id, operation, payload, created_at FROM sync_outbox WHERE id > $1 ORDER BY id ASC LIMIT 200',
        [Number.isFinite(sinceId) ? sinceId : 0],
      );
      return sendJson(res, 200, { items: rows });
    }

    return sendJson(res, 404, { error: 'Not found' });
  } catch (err) {
    if (err instanceof HttpError) {
      return sendJson(res, err.status, { error: err.message });
    }
    console.error('[ERROR]', err);
    return sendJson(res, 500, { error: err.message || 'Internal error' });
  }
});

server.listen(PORT, () => {
  console.log(`Unified Core Backend listening on port ${PORT}`);
});
