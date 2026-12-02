import http from 'node:http';
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { hashPassword, signToken, verifyPassword, verifyToken } from './auth.js';
import { createStore } from './store.js';
import { REPO_ROOT, getCatalogSummary, getCombinedCatalog, probeServiceHealth } from './registry.js';
import {
  analyzeSecurityLogs,
  decryptTextWithPassphrase,
  encryptTextWithPassphrase,
  generateKeyPair,
  generateStrongPassword,
  generateTotp,
  generateWireGuardKeypair,
  getHostTelemetry,
  inspectTlsCertificate,
  lookupDns,
  parseCurlCommand,
  parseNdefPayload,
  queryAiAssistant,
  runApiStudioRequest,
  runAuthorizedScan,
  synthesizeNativeAssistantReply,
  verifyNfcReadback,
} from './adapters.js';

const PORT = Number(process.env.PORT || 3000);
const MAX_BODY_BYTES = 1024 * 1024; // 1 MiB
const WEB_ROOT = path.join(REPO_ROOT, 'apps/web');
const BRANDING_PATH = path.join(REPO_ROOT, 'core/configuration/branding.json');

const MIME_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.ico': 'image/x-icon',
};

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

function sendStaticFile(res, reqPath) {
  const safePath = reqPath === '/' ? '/index.html' : reqPath;
  const resolved = path.resolve(WEB_ROOT, `.${safePath}`);
  if (!resolved.startsWith(WEB_ROOT + path.sep) && resolved !== path.join(WEB_ROOT, 'index.html')) {
    return sendJson(res, 403, { error: 'Forbidden' });
  }
  if (!fs.existsSync(resolved) || fs.statSync(resolved).isDirectory()) {
    return false;
  }
  const ext = path.extname(resolved).toLowerCase();
  res.writeHead(200, { 'Content-Type': MIME_TYPES[ext] || 'application/octet-stream' });
  fs.createReadStream(resolved).pipe(res);
  return true;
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

function authenticate(req, jwtSecret) {
  const auth = req.headers.authorization || '';
  if (!auth.startsWith('Bearer ')) return null;
  return verifyToken(auth.slice(7), jwtSecret);
}

function hasRole(claims, allowed) {
  return claims && allowed.includes(claims.role);
}

function loadBranding() {
  try {
    return JSON.parse(fs.readFileSync(BRANDING_PATH, 'utf8'));
  } catch {
    return { platformName: 'Unified Cyber & IT Platform', shortName: 'UnifiedPlatform' };
  }
}

export function createAppServer({ store, jwtSecret = process.env.JWT_SECRET || crypto.randomBytes(32).toString('hex') }) {
  return http.createServer(async (req, res) => {
    if (req.method === 'OPTIONS') return sendJson(res, 204, {});

    const url = new URL(req.url || '/', `http://${req.headers.host || 'localhost'}`);
    const reqPath = url.pathname;

    try {
      if (req.method === 'GET' && reqPath === '/health') {
        const health = await store.healthCheck();
        return sendJson(res, 200, health);
      }

      if (req.method === 'GET' && reqPath === '/api/v1/branding') {
        return sendJson(res, 200, loadBranding());
      }

      if (req.method === 'POST' && reqPath === '/api/v1/auth/register') {
        const { username, email, displayName, password } = await readBody(req);
        if (!username || !email || !password) {
          return sendJson(res, 400, { error: 'username, email, and password are required' });
        }
        const pwHash = hashPassword(password);
        try {
          const user = await store.createUser({ username, email, displayName, passwordHash: pwHash });
          const primaryRole = (user.roles && user.roles[0]) || 'viewer';
          await store.audit(user.id, 'register', 'users', user.id);
          const token = signToken({ sub: user.id, username: user.username, role: primaryRole }, jwtSecret);
          return sendJson(res, 201, { user, token });
        } catch (err) {
          if (err.code === '23505') {
            return sendJson(res, 409, { error: 'Username or email already exists' });
          }
          throw err;
        }
      }

      if (req.method === 'POST' && reqPath === '/api/v1/auth/login') {
        const { username, password } = await readBody(req);
        if (!username || !password) {
          return sendJson(res, 400, { error: 'username and password are required' });
        }
        const user = await store.findUserByUsername(username);
        if (!user || !verifyPassword(password, user.password_hash)) {
          return sendJson(res, 401, { error: 'Invalid credentials' });
        }
        const primaryRole = (user.roles && user.roles[0]) || 'viewer';
        const token = signToken({ sub: user.id, username: user.username, role: primaryRole }, jwtSecret);
        await store.audit(user.id, 'login', 'users', user.id);
        return sendJson(res, 200, {
          token,
          user: { id: user.id, username: user.username, email: user.email, roles: user.roles || [primaryRole] },
        });
      }

      // Public read-only repository catalog & summary (or static web UI)
      if (req.method === 'GET' && !reqPath.startsWith('/api/')) {
        if (sendStaticFile(res, reqPath)) return;
        if (sendStaticFile(res, '/index.html')) return;
      }

      if (req.method === 'GET' && reqPath === '/api/v1/modules') {
        const modulesDir = path.join(REPO_ROOT, 'modules');
        const dirs = fs.existsSync(modulesDir)
          ? fs.readdirSync(modulesDir, { withFileTypes: true }).filter((d) => d.isDirectory()).map((d) => d.name).sort()
          : [];
        const modules = dirs.map((name) => JSON.parse(fs.readFileSync(path.join(modulesDir, name, 'manifest.json'), 'utf8')));
        return sendJson(res, 200, { count: modules.length, items: modules });
      }

      if (req.method === 'GET' && reqPath === '/api/v1/repositories') {
        const category = url.searchParams.get('category');
        const profile = url.searchParams.get('profile');
        const mode = url.searchParams.get('mode');
        const q = (url.searchParams.get('q') || '').trim().toLowerCase();

        const all = getCombinedCatalog();
        const filtered = all.filter((item) => {
          if (category && item.category !== category) return false;
          if (profile && item.composeProfile !== profile) return false;
          if (mode && item.integrationMode !== mode) return false;
          if (q) {
            const hay = `${item.id} ${item.name} ${item.category} ${item.description} ${item.capabilities.join(' ')}`.toLowerCase();
            if (!hay.includes(q)) return false;
          }
          return true;
        });

        return sendJson(res, 200, {
          summary: getCatalogSummary(all),
          items: filtered,
        });
      }

      const repoHealthMatch = reqPath.match(/^\/api\/v1\/repositories\/([^/]+)\/health$/);
      if (req.method === 'GET' && repoHealthMatch) {
        const id = decodeURIComponent(repoHealthMatch[1]);
        const service = getCombinedCatalog().find((s) => s.id === id);
        if (!service) return sendJson(res, 404, { error: 'Repository not found in catalog' });
        const status = await probeServiceHealth(service);
        return sendJson(res, 200, status);
      }

      // Protected routes
      const claims = authenticate(req, jwtSecret);
      if (!claims) return sendJson(res, 401, { error: 'Unauthorized' });

      if (req.method === 'GET' && reqPath === '/api/v1/services') {
        return sendJson(res, 200, { items: getCombinedCatalog() });
      }

      if (req.method === 'GET' && reqPath === '/api/v1/search') {
        const q = url.searchParams.get('q') || '';
        return sendJson(res, 200, await store.globalSearch(q));
      }

      if (req.method === 'GET' && reqPath === '/api/v1/notifications') {
        return sendJson(res, 200, { items: await store.listNotifications() });
      }

      const notifReadMatch = reqPath.match(/^\/api\/v1\/notifications\/([^/]+)\/read$/);
      if (req.method === 'POST' && notifReadMatch) {
        const item = await store.markNotificationRead(decodeURIComponent(notifReadMatch[1]));
        return sendJson(res, 200, { item });
      }

      if (req.method === 'GET' && reqPath === '/api/v1/dashboard/summary') {
        const [dataSummary, catalogSummary] = await Promise.all([
          store.getSummary(),
          Promise.resolve(getCatalogSummary()),
        ]);
        return sendJson(res, 200, { ...dataSummary, ...catalogSummary });
      }

      if (req.method === 'GET' && reqPath === '/api/v1/assets') {
        return sendJson(res, 200, { items: await store.listAssets() });
      }

      if (req.method === 'POST' && reqPath === '/api/v1/assets') {
        const { assetTag, name, assetType, metadata } = await readBody(req);
        if (!assetTag || !name || !assetType) {
          return sendJson(res, 400, { error: 'assetTag, name, assetType required' });
        }
        try {
          const item = await store.createAsset({ assetTag, name, assetType, ownerUserId: claims.sub, metadata });
          await store.audit(claims.sub, 'create', 'assets', item.id);
          return sendJson(res, 201, { item });
        } catch (err) {
          if (err.code === '23505') return sendJson(res, 409, { error: 'Asset tag already exists' });
          throw err;
        }
      }

      if (req.method === 'GET' && reqPath === '/api/v1/racks') {
        return sendJson(res, 200, { items: await store.listRacks() });
      }

      const rackMountMatch = reqPath.match(/^\/api\/v1\/racks\/([^/]+)\/mount$/);
      if (req.method === 'POST' && rackMountMatch) {
        const { unitNumber, label, status } = await readBody(req);
        if (!unitNumber || !label) return sendJson(res, 400, { error: 'unitNumber and label required' });
        const rack = await store.mountRackUnit(decodeURIComponent(rackMountMatch[1]), { unitNumber, label, status });
        if (!rack) return sendJson(res, 404, { error: 'Rack not found' });
        await store.audit(claims.sub, 'mount_rack_unit', 'racks', rack.id, { unitNumber, label });
        return sendJson(res, 200, { item: rack });
      }

      if (req.method === 'GET' && reqPath === '/api/v1/networks') {
        return sendJson(res, 200, { items: await store.listNetworks() });
      }

      if (req.method === 'POST' && reqPath === '/api/v1/networks') {
        const { name, cidr, vlanId, gateway, description } = await readBody(req);
        if (!name || !cidr) return sendJson(res, 400, { error: 'name and cidr required' });
        const item = await store.createNetwork({ name, cidr, vlanId, gateway, description });
        await store.audit(claims.sub, 'create', 'networks', item.id);
        return sendJson(res, 201, { item });
      }

      if (req.method === 'GET' && reqPath === '/api/v1/projects') {
        return sendJson(res, 200, { items: await store.listProjects() });
      }

      if (req.method === 'POST' && reqPath === '/api/v1/projects') {
        const { key, name, description } = await readBody(req);
        if (!key || !name) return sendJson(res, 400, { error: 'key and name required' });
        const item = await store.createProject({ key, name, description });
        await store.audit(claims.sub, 'create', 'projects', item.id);
        return sendJson(res, 201, { item });
      }

      if (req.method === 'GET' && reqPath === '/api/v1/work-items') {
        return sendJson(res, 200, { items: await store.listWorkItems() });
      }

      if (req.method === 'POST' && reqPath === '/api/v1/work-items') {
        const { itemType, title, description, priority, relatedAssetId, projectId } = await readBody(req);
        if (!itemType || !title) return sendJson(res, 400, { error: 'itemType and title required' });
        const item = await store.createWorkItem({ itemType, title, description, priority, reporterId: claims.sub, relatedAssetId, projectId });
        await store.audit(claims.sub, 'create', 'work_items', item.id);
        return sendJson(res, 201, { item });
      }

      const wiMatch = reqPath.match(/^\/api\/v1\/work-items\/([^/]+)$/);
      if (req.method === 'PATCH' && wiMatch) {
        const { status } = await readBody(req);
        if (!status) return sendJson(res, 400, { error: 'status required' });
        const item = await store.updateWorkItemStatus(decodeURIComponent(wiMatch[1]), status);
        if (!item) return sendJson(res, 404, { error: 'Work item not found' });
        await store.audit(claims.sub, 'update_status', 'work_items', item.id, { status });
        return sendJson(res, 200, { item });
      }

      if (req.method === 'GET' && reqPath === '/api/v1/scans') {
        return sendJson(res, 200, { items: await store.listScans() });
      }

      if (req.method === 'POST' && reqPath === '/api/v1/scans') {
        if (!hasRole(claims, ['super_admin', 'sec_analyst'])) {
          return sendJson(res, 403, { error: 'Forbidden: requires sec_analyst or super_admin role' });
        }
        const { engine, target, content, assetId } = await readBody(req);
        if (!engine || !target) {
          return sendJson(res, 400, { error: 'engine and target required' });
        }
        let result;
        try {
          result = await runAuthorizedScan(engine, target, { content });
        } catch (err) {
          return sendJson(res, 400, { error: err.message });
        }
        const scan = await store.createScan({
          engine,
          target,
          assetId: assetId || null,
          authorizedBy: claims.sub,
          status: result.status,
          summary: result.summary,
        });
        for (const f of result.findings || []) {
          await store.createSecurityFinding({
            sourceEngine: f.sourceEngine || engine,
            severity: f.severity || 'medium',
            title: f.title,
            description: f.description || '',
            assetId: assetId || null,
            scanId: scan.id,
          });
        }
        await store.audit(claims.sub, 'execute_scan', 'scans', scan.id, { engine, target, assetId: assetId || null });
        return sendJson(res, 201, { item: scan });
      }

      const escalateMatch = reqPath.match(/^\/api\/v1\/security\/findings\/([^/]+)\/escalate$/);
      if (req.method === 'POST' && escalateMatch) {
        if (!hasRole(claims, ['super_admin', 'sec_analyst'])) {
          return sendJson(res, 403, { error: 'Forbidden: requires sec_analyst or super_admin role' });
        }
        const out = await store.escalateFinding(decodeURIComponent(escalateMatch[1]), claims.sub);
        if (!out) return sendJson(res, 404, { error: 'Finding not found' });
        await store.audit(claims.sub, 'escalate_finding', 'security_findings', out.finding.id, { incidentId: out.incident.id });
        return sendJson(res, 201, out);
      }

      if (req.method === 'GET' && reqPath === '/api/v1/security/findings') {
        return sendJson(res, 200, { items: await store.listSecurityFindings() });
      }

      if (req.method === 'POST' && reqPath === '/api/v1/security/findings') {
        const { sourceEngine, severity, title, description, cveId } = await readBody(req);
        if (!sourceEngine || !severity || !title) {
          return sendJson(res, 400, { error: 'sourceEngine, severity, title required' });
        }
        const item = await store.createSecurityFinding({ sourceEngine, severity, title, description, cveId });
        await store.audit(claims.sub, 'create', 'security_findings', item.id);
        return sendJson(res, 201, { item });
      }

      if (req.method === 'GET' && reqPath === '/api/v1/knowledge') {
        return sendJson(res, 200, { items: await store.listKnowledgeItems() });
      }

      if (req.method === 'POST' && reqPath === '/api/v1/knowledge') {
        const { category, title, content, tags } = await readBody(req);
        if (!title || !content) return sendJson(res, 400, { error: 'title and content required' });
        const item = await store.createKnowledgeItem({ category, title, content, tags, authorId: claims.sub });
        await store.audit(claims.sub, 'create', 'knowledge_items', item.id);
        return sendJson(res, 201, { item });
      }

      if (req.method === 'GET' && reqPath === '/api/v1/api-requests') {
        return sendJson(res, 200, { items: await store.listApiRequests() });
      }

      if (req.method === 'POST' && reqPath === '/api/v1/api-requests') {
        const { collectionName, name, method, url: reqUrl, headers, body } = await readBody(req);
        if (!name || !reqUrl) return sendJson(res, 400, { error: 'name and url required' });
        const item = await store.createApiRequest({
          ownerId: claims.sub,
          collectionName,
          name,
          method,
          url: reqUrl,
          headers,
          body,
        });
        return sendJson(res, 201, { item });
      }

      if (req.method === 'POST' && reqPath === '/api/v1/totp/generate') {
        // Strict secret isolation: compute TOTP in-memory and never log or persist the secret
        const { secret, digits, period } = await readBody(req);
        if (!secret) return sendJson(res, 400, { error: 'secret required' });
        try {
          const result = generateTotp(secret, { digits: Number(digits || 6), period: Number(period || 30) });
          return sendJson(res, 200, result);
        } catch (err) {
          return sendJson(res, 400, { error: err.message });
        }
      }

      if (req.method === 'GET' && reqPath === '/api/v1/comms/messages') {
        const channel = url.searchParams.get('channel') || '';
        return sendJson(res, 200, { items: await store.listMessages(channel) });
      }

      if (req.method === 'POST' && reqPath === '/api/v1/comms/messages') {
        const { channel, transport, body } = await readBody(req);
        if (!body) return sendJson(res, 400, { error: 'body required' });
        const item = await store.createMessage({
          channel: channel || '#general',
          transport: transport || 'unified_chat',
          sender: claims.username,
          body,
        });
        return sendJson(res, 201, { item });
      }

      if (req.method === 'GET' && reqPath === '/api/v1/diagrams') {
        return sendJson(res, 200, { items: await store.listDiagrams() });
      }

      if (req.method === 'POST' && reqPath === '/api/v1/diagrams') {
        const { title, nodes, edges } = await readBody(req);
        if (!title) return sendJson(res, 400, { error: 'title required' });
        const item = await store.createDiagram({ title, nodes, edges });
        return sendJson(res, 201, { item });
      }

      if (req.method === 'POST' && reqPath === '/api/v1/crypto/tls-inspect') {
        const { host, port } = await readBody(req);
        if (!host) return sendJson(res, 400, { error: 'host required' });
        try {
          return sendJson(res, 200, await inspectTlsCertificate(host, port || 443));
        } catch (err) {
          return sendJson(res, 400, { error: err.message });
        }
      }

      if (req.method === 'POST' && reqPath === '/api/v1/crypto/keygen') {
        const { algorithm } = await readBody(req);
        return sendJson(res, 200, generateKeyPair(algorithm || 'ed25519'));
      }

      if (req.method === 'POST' && reqPath === '/api/v1/crypto/encrypt') {
        const { plaintext, passphrase } = await readBody(req);
        if (!plaintext || !passphrase) return sendJson(res, 400, { error: 'plaintext and passphrase required' });
        try {
          return sendJson(res, 200, { ciphertext: encryptTextWithPassphrase(plaintext, passphrase) });
        } catch (err) {
          return sendJson(res, 400, { error: err.message });
        }
      }

      if (req.method === 'POST' && reqPath === '/api/v1/crypto/decrypt') {
        const { ciphertext, passphrase } = await readBody(req);
        if (!ciphertext || !passphrase) return sendJson(res, 400, { error: 'ciphertext and passphrase required' });
        try {
          return sendJson(res, 200, { plaintext: decryptTextWithPassphrase(ciphertext, passphrase) });
        } catch (err) {
          return sendJson(res, 400, { error: err.message });
        }
      }

      if (req.method === 'POST' && reqPath === '/api/v1/network/dns') {
        const { domain, type } = await readBody(req);
        if (!domain) return sendJson(res, 400, { error: 'domain required' });
        try {
          return sendJson(res, 200, await lookupDns(domain, type || 'A'));
        } catch (err) {
          return sendJson(res, 400, { error: err.message });
        }
      }

      if (req.method === 'POST' && reqPath === '/api/v1/hardware/ndef-parse') {
        const { payload } = await readBody(req);
        if (!payload) return sendJson(res, 400, { error: 'payload required' });
        try {
          return sendJson(res, 200, parseNdefPayload(payload));
        } catch (err) {
          return sendJson(res, 400, { error: err.message });
        }
      }

      if (req.method === 'GET' && reqPath === '/api/v1/security/telemetry') {
        return sendJson(res, 200, getHostTelemetry());
      }

      if (req.method === 'POST' && reqPath === '/api/v1/security/analyze-logs') {
        const { logs } = await readBody(req);
        if (!logs) return sendJson(res, 400, { error: 'logs required' });
        return sendJson(res, 200, analyzeSecurityLogs(logs));
      }

      if (req.method === 'GET' && reqPath === '/api/v1/vault/items') {
        return sendJson(res, 200, { items: await store.listVaultItems(claims.sub) });
      }

      if (req.method === 'POST' && reqPath === '/api/v1/vault/items') {
        const { title, username, secret, masterPassphrase, url: itemUrl, notes } = await readBody(req);
        if (!title || !secret || !masterPassphrase) {
          return sendJson(res, 400, { error: 'title, secret, and masterPassphrase required' });
        }
        try {
          const encryptedSecret = encryptTextWithPassphrase(secret, masterPassphrase);
          const item = await store.createVaultItem({
            ownerId: claims.sub,
            title,
            username,
            encryptedSecret,
            url: itemUrl,
            notes,
          });
          return sendJson(res, 201, { item });
        } catch (err) {
          return sendJson(res, 400, { error: err.message });
        }
      }

      const vaultDecryptMatch = reqPath.match(/^\/api\/v1\/vault\/items\/([^/]+)\/decrypt$/);
      if (req.method === 'POST' && vaultDecryptMatch) {
        const { masterPassphrase } = await readBody(req);
        if (!masterPassphrase) return sendJson(res, 400, { error: 'masterPassphrase required' });
        const items = await store.listVaultItems(claims.sub);
        const found = items.find((v) => v.id === decodeURIComponent(vaultDecryptMatch[1]));
        if (!found) return sendJson(res, 404, { error: 'Vault item not found' });
        try {
          const secret = decryptTextWithPassphrase(found.encrypted_secret, masterPassphrase);
          return sendJson(res, 200, { secret });
        } catch {
          return sendJson(res, 403, { error: 'Invalid master passphrase' });
        }
      }

      if (req.method === 'POST' && reqPath === '/api/v1/vault/password-generate') {
        const { length } = await readBody(req);
        return sendJson(res, 200, generateStrongPassword(length || 20));
      }

      if (req.method === 'GET' && reqPath === '/api/v1/licenses') {
        return sendJson(res, 200, { items: await store.listLicenses() });
      }

      if (req.method === 'POST' && reqPath === '/api/v1/licenses') {
        const { name, seats, used, expiresAt, vendor } = await readBody(req);
        if (!name) return sendJson(res, 400, { error: 'name required' });
        return sendJson(res, 201, { item: await store.createLicense({ name, seats, used, expiresAt, vendor }) });
      }

      if (req.method === 'GET' && reqPath === '/api/v1/directory') {
        return sendJson(res, 200, { items: await store.listDirectory() });
      }

      if (req.method === 'POST' && reqPath === '/api/v1/directory') {
        const { name, department, role, email } = await readBody(req);
        if (!name) return sendJson(res, 400, { error: 'name required' });
        return sendJson(res, 201, { item: await store.createDirectoryEntry({ name, department, role, email }) });
      }

      if (req.method === 'GET' && reqPath === '/api/v1/network/blocklist') {
        return sendJson(res, 200, { items: await store.listDnsBlocklist() });
      }

      if (req.method === 'POST' && reqPath === '/api/v1/network/blocklist') {
        const { domain, category } = await readBody(req);
        if (!domain) return sendJson(res, 400, { error: 'domain required' });
        return sendJson(res, 201, { item: await store.addDnsBlockRule({ domain, category }) });
      }

      if (req.method === 'GET' && reqPath === '/api/v1/network/peers') {
        return sendJson(res, 200, { items: await store.listMeshPeers() });
      }

      if (req.method === 'POST' && reqPath === '/api/v1/network/peers') {
        const { hostname } = await readBody(req);
        if (!hostname) return sendJson(res, 400, { error: 'hostname required' });
        const keys = generateWireGuardKeypair();
        const item = await store.addMeshPeer({ hostname, publicKey: keys.publicKey });
        return sendJson(res, 201, { item, privateKey: keys.privateKey });
      }

      if (req.method === 'POST' && reqPath === '/api/v1/ai/chat') {
        const { prompt, model, useRag } = await readBody(req);
        if (!prompt) return sendJson(res, 400, { error: 'prompt required' });
        const searchResults = await store.globalSearch(prompt);
        let ragContext = '';
        if (useRag) {
          const [knowledge, findings] = await Promise.all([
            store.listKnowledgeItems(),
            store.listSecurityFindings(),
          ]);
          const kSnippets = knowledge.slice(0, 3).map((k) => `- [Knowledge: ${k.title}] ${k.content}`);
          const fSnippets = findings.slice(0, 3).map((f) => `- [Finding: ${f.severity}] ${f.title}`);
          ragContext = [...kSnippets, ...fSnippets].join('\n');
        }
        const reply = await queryAiAssistant(prompt, model, ragContext);
        if (!reply.connected) {
          return sendJson(res, 200, {
            connected: true,
            provider: 'unified-builtin-rag',
            model: 'local-synthesis',
            ragApplied: true,
            reply: synthesizeNativeAssistantReply(prompt, searchResults),
          });
        }
        return sendJson(res, 200, reply);
      }

      if (req.method === 'POST' && reqPath === '/api/v1/sync/push') {
        const { deviceId, mutations } = await readBody(req);
        if (!deviceId || !Array.isArray(mutations)) {
          return sendJson(res, 400, { error: 'deviceId and mutations[] required' });
        }
        for (const m of mutations) {
          if (!m || !m.entityTable || m.entityId == null || !m.operation) {
            throw new HttpError(400, 'Each mutation requires entityTable, entityId, and operation');
          }
        }
        const accepted = await store.pushSyncMutations(deviceId, mutations);
        await store.audit(claims.sub, 'sync_push', 'sync_outbox', deviceId, { count: accepted });
        return sendJson(res, 200, { accepted });
      }

      if (req.method === 'GET' && reqPath === '/api/v1/sync/pull') {
        const sinceId = Number(url.searchParams.get('sinceId') || 0);
        const items = await store.pullSyncMutations(Number.isFinite(sinceId) ? sinceId : 0);
        return sendJson(res, 200, { items });
      }

      if (req.method === 'GET' && reqPath === '/api/v1/sync/snapshot') {
        return sendJson(res, 200, await store.getSyncSnapshot());
      }

      if (req.method === 'GET' && reqPath === '/api/v1/audit-logs') {
        return sendJson(res, 200, { items: await store.listAuditLogs(50) });
      }

      if (req.method === 'POST' && reqPath === '/api/v1/api-studio/import-curl') {
        const { curl } = await readBody(req);
        try {
          const parsed = parseCurlCommand(curl);
          return sendJson(res, 200, parsed);
        } catch (err) {
          return sendJson(res, 400, { error: err.message });
        }
      }

      if (req.method === 'POST' && reqPath === '/api/v1/api-studio/execute') {
        const { method, url: targetUrl, headers, body, assertions } = await readBody(req);
        if (!targetUrl) return sendJson(res, 400, { error: 'url required' });
        try {
          const result = await runApiStudioRequest({ method, url: targetUrl, headers, body, assertions });
          await store.audit(claims.sub, 'api_studio_execute', 'api_requests', targetUrl, {
            method: method || 'GET',
            status: result.status,
          });
          return sendJson(res, 200, result);
        } catch (err) {
          return sendJson(res, 400, { error: err.message });
        }
      }

      if (req.method === 'GET' && reqPath === '/api/v1/hardware/nfc-profiles') {
        return sendJson(res, 200, { items: await store.listNfcProfiles() });
      }

      if (req.method === 'POST' && reqPath === '/api/v1/hardware/nfc-profiles') {
        const { name, recordType, payload, capacityBytes, verified } = await readBody(req);
        if (!name || !payload) return sendJson(res, 400, { error: 'name and payload required' });
        const parsed = parseNdefPayload(payload);
        if (!parsed.safeToOpen) {
          return sendJson(res, 400, { error: 'Unsafe NDEF payload rejected', parsed });
        }
        const item = await store.createNfcProfile({ name, recordType, payload, capacityBytes, verified });
        await store.audit(claims.sub, 'create_nfc_profile', 'nfc_profiles', item.id, { recordType: item.recordType });
        return sendJson(res, 201, { item });
      }

      if (req.method === 'POST' && reqPath === '/api/v1/hardware/nfc-verify') {
        const { expectedPayload, actualPayload } = await readBody(req);
        if (expectedPayload === undefined || actualPayload === undefined) {
          return sendJson(res, 400, { error: 'expectedPayload and actualPayload required' });
        }
        return sendJson(res, 200, verifyNfcReadback(expectedPayload, actualPayload));
      }

      if (req.method === 'GET' && reqPath === '/api/v1/admin/settings') {
        return sendJson(res, 200, { settings: await store.getAdminSettings() });
      }

      if (req.method === 'PUT' && reqPath === '/api/v1/admin/settings') {
        if (!hasRole(claims, ['super_admin', 'it_admin'])) {
          return sendJson(res, 403, { error: 'Forbidden: admin role required' });
        }
        const patch = await readBody(req);
        const settings = await store.updateAdminSettings(patch);
        await store.audit(claims.sub, 'update_admin_settings', 'admin_settings', 'global', patch);
        return sendJson(res, 200, { settings });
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
}

if (import.meta.url === pathToFileURL(process.argv[1] || '').href) {
  const jwtSecret = process.env.JWT_SECRET || crypto.randomBytes(32).toString('hex');
  if (!process.env.JWT_SECRET) {
    console.warn('[WARN] JWT_SECRET not set; using ephemeral secret for this process.');
  }
  const store = await createStore();
  const server = createAppServer({ store, jwtSecret });
  server.listen(PORT, () => {
    console.log(`Unified Core Backend (${store.mode}) listening on http://localhost:${PORT}`);
  });
}
