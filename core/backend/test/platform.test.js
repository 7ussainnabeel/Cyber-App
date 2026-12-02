import test from 'node:test';
import assert from 'node:assert/strict';
import { hashPassword, verifyPassword, signToken, verifyToken } from '../src/auth.js';
import { getCombinedCatalog, getCatalogSummary } from '../src/registry.js';
import {
  decryptTextWithPassphrase,
  encryptTextWithPassphrase,
  generateKeyPair,
  generateTotp,
  isValidScanTarget,
  parseCurlCommand,
  parseNdefPayload,
  scanLocalSbomAndMobile,
  scanSecrets,
  verifyNfcReadback,
} from '../src/adapters.js';
import { createStore } from '../src/store.js';
import { createAppServer } from '../src/server.js';

test('auth: password hash and JWT roundtrip', () => {
  const hash = hashPassword('SuperSecret!123');
  assert.equal(verifyPassword('SuperSecret!123', hash), true);
  assert.equal(verifyPassword('wrong', hash), false);

  const secret = 'test-jwt-secret';
  const token = signToken({ sub: 'u1', username: 'admin', role: 'super_admin' }, secret, 60);
  const claims = verifyToken(token, secret);
  assert.equal(claims.sub, 'u1');
  assert.equal(claims.username, 'admin');
  assert.equal(verifyToken(`${token}x`, secret), null);
});

test('registry: combines all 73 upstream repositories', () => {
  const items = getCombinedCatalog();
  const summary = getCatalogSummary(items);
  assert.ok(items.length >= 73, `Expected >= 73 repositories, got ${items.length}`);
  assert.equal(summary.presentOnDisk, 73);
  assert.ok(items.some((i) => i.id === 'wazuh' && i.category === 'Cybersecurity'));
  assert.ok(items.some((i) => i.id === 'vaultwarden' && i.composeProfile === 'vault'));
  assert.ok(items.some((i) => i.id === 'ollama' && i.composeProfile === 'ai'));
  assert.ok(items.some((i) => i.id === 'authentik' && i.category === 'Identity & Vault'));
  assert.ok(items.some((i) => i.id === 'kiwix' && i.category === 'Knowledge & Docs'));
});

test('adapters: TOTP, Gitleaks, age crypto, keygen, NDEF, and SBOM', () => {
  const res = generateTotp('JBSWY3DPEHPK3PXP', { timestampMs: 1700000000000 });
  assert.match(res.code, /^\d{6}$/);
  assert.equal(isValidScanTarget('127.0.0.1'), true);
  assert.equal(isValidScanTarget('127.0.0.1; rm -rf /'), false);

  const secrets = scanSecrets('const key = "AKIA1234567890ABCDEF";');
  assert.equal(secrets.length, 1);
  assert.equal(secrets[0].ruleId, 'aws-access-key');

  const enc = encryptTextWithPassphrase('classified-payload', 'my-passphrase');
  assert.equal(decryptTextWithPassphrase(enc, 'my-passphrase'), 'classified-payload');

  const kp = generateKeyPair('ed25519');
  assert.ok(kp.publicKey.includes('BEGIN PUBLIC KEY'));

  const ndef = parseNdefPayload('javascript:alert(1)');
  assert.equal(ndef.risk, 'high');
  assert.equal(ndef.safeToOpen, false);

  const sbom = scanLocalSbomAndMobile();
  assert.ok(sbom.packages.some((p) => p.name === 'pg'));

  const parsedCurl = parseCurlCommand('curl -X POST -H "Content-Type: application/json" -d \'{"a":1}\' https://example.com/api');
  assert.equal(parsedCurl.method, 'POST');
  assert.equal(parsedCurl.url, 'https://example.com/api');
  assert.equal(parsedCurl.headers['Content-Type'], 'application/json');
  assert.equal(parsedCurl.body, '{"a":1}');

  const nfcOk = verifyNfcReadback('https://unified.local/a', 'https://unified.local/a');
  assert.equal(nfcOk.verified, true);
  const nfcBad = verifyNfcReadback('https://unified.local/a', 'javascript:alert(1)');
  assert.equal(nfcBad.verified, false);
});

test('server: full API integration in standalone mode', async () => {
  const store = await createStore({ standalone: true, persist: false });
  const server = createAppServer({ store, jwtSecret: 'integration-secret' });

  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const { port } = server.address();
  const base = `http://127.0.0.1:${port}`;

  try {
    // Health & Web UI
    const health = await fetch(`${base}/health`).then((r) => r.json());
    assert.equal(health.status, 'ok');

    const htmlRes = await fetch(`${base}/`);
    assert.equal(htmlRes.status, 200);
    const html = await htmlRes.text();
    assert.ok(html.includes('Unified Cyber'));

    // Public catalog & consolidated modules
    const repoRes = await fetch(`${base}/api/v1/repositories`).then((r) => r.json());
    assert.ok(repoRes.items.length >= 73);

    const modRes = await fetch(`${base}/api/v1/modules`).then((r) => r.json());
    assert.equal(modRes.count, 8);
    const totalInModules = modRes.items.reduce((sum, m) => sum + m.repositoryCount, 0);
    assert.equal(totalInModules, 73);

    // Protected route requires auth
    const unauth = await fetch(`${base}/api/v1/assets`);
    assert.equal(unauth.status, 401);

    // Register & Login
    const reg = await fetch(`${base}/api/v1/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ username: 'operator', email: 'op@unified.local', password: 'Password123!' }),
    }).then((r) => r.json());
    assert.ok(reg.token);

    const authHeaders = {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${reg.token}`,
    };

    // Create asset
    const assetRes = await fetch(`${base}/api/v1/assets`, {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({ assetTag: 'TEST-01', name: 'Test Node', assetType: 'server' }),
    });
    assert.equal(assetRes.status, 201);

    // Execute safe scan
    const scanRes = await fetch(`${base}/api/v1/scans`, {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({ engine: 'trivy', target: 'unified-core-backend' }),
    });
    assert.equal(scanRes.status, 201);

    // Generate TOTP
    const totpRes = await fetch(`${base}/api/v1/totp/generate`, {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({ secret: 'JBSWY3DPEHPK3PXP' }),
    }).then((r) => r.json());
    assert.match(totpRes.code, /^\d{6}$/);

    // Sync push & pull
    const pushRes = await fetch(`${base}/api/v1/sync/push`, {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({
        deviceId: 'test-device',
        mutations: [{ entityTable: 'assets', entityId: 'TEST-01', operation: 'upsert', payload: { name: 'Test Node' } }],
      }),
    }).then((r) => r.json());
    assert.equal(pushRes.accepted, 1);

    const pullRes = await fetch(`${base}/api/v1/sync/pull?sinceId=0`, { headers: authHeaders }).then((r) => r.json());
    assert.equal(pullRes.items.length, 1);

    // Gitleaks secret scan creates finding
    const leakScan = await fetch(`${base}/api/v1/scans`, {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({ engine: 'gitleaks', target: 'repo-env', content: 'AWS=AKIA1234567890ABCDEF' }),
    }).then((r) => r.json());
    assert.equal(leakScan.item.summary.matchesCount, 1);

    // Kanban work item status update
    const wiCreate = await fetch(`${base}/api/v1/work-items`, {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({ itemType: 'task', title: 'Test Kanban', priority: 'high' }),
    }).then((r) => r.json());
    const wiPatch = await fetch(`${base}/api/v1/work-items/${wiCreate.item.id}`, {
      method: 'PATCH',
      headers: authHeaders,
      body: JSON.stringify({ status: 'done' }),
    }).then((r) => r.json());
    assert.equal(wiPatch.item.status, 'done');

    // Comms & BitChat mesh message
    const msgRes = await fetch(`${base}/api/v1/comms/messages`, {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({ channel: '#bitchat-mesh', transport: 'ble_mesh', body: 'ping mesh' }),
    });
    assert.equal(msgRes.status, 201);

    // Crypto encrypt/decrypt + NDEF parse
    const encRes = await fetch(`${base}/api/v1/crypto/encrypt`, {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({ plaintext: 'hello', passphrase: 'pass' }),
    }).then((r) => r.json());
    const decRes = await fetch(`${base}/api/v1/crypto/decrypt`, {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({ ciphertext: encRes.ciphertext, passphrase: 'pass' }),
    }).then((r) => r.json());
    assert.equal(decRes.plaintext, 'hello');

    const ndefRes = await fetch(`${base}/api/v1/hardware/ndef-parse`, {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({ payload: 'https://example.com' }),
    }).then((r) => r.json());
    assert.equal(ndefRes.kind, 'uri');
    assert.equal(ndefRes.safeToOpen, true);

    // Cross-module workflow: Asset -> Linked Scan -> Finding -> Escalate -> Incident -> Global Search -> Notifications
    const createdAsset = await fetch(`${base}/api/v1/assets`, {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({ assetTag: 'SRV-CORE-99', name: 'CrossModule Node', assetType: 'server' }),
    }).then((r) => r.json());

    const linkedScan = await fetch(`${base}/api/v1/scans`, {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({
        engine: 'gitleaks',
        target: 'SRV-CORE-99',
        assetId: createdAsset.item.id,
        content: 'TOKEN=AKIA9999999999ABCDEF',
      }),
    }).then((r) => r.json());
    assert.equal(linkedScan.item.asset_id, createdAsset.item.id);

    const findingsList = await fetch(`${base}/api/v1/security/findings`, { headers: authHeaders }).then((r) => r.json());
    const linkedFinding = findingsList.items.find((f) => f.scan_id === linkedScan.item.id);
    assert.ok(linkedFinding);
    assert.equal(linkedFinding.asset_id, createdAsset.item.id);

    const escalated = await fetch(`${base}/api/v1/security/findings/${linkedFinding.id}/escalate`, {
      method: 'POST',
      headers: authHeaders,
    }).then((r) => r.json());
    assert.equal(escalated.finding.status, 'escalated');
    assert.equal(escalated.incident.related_asset_id, createdAsset.item.id);
    assert.equal(escalated.incident.related_finding_id, linkedFinding.id);

    const searchRes = await fetch(`${base}/api/v1/search?q=CrossModule`, { headers: authHeaders }).then((r) => r.json());
    assert.equal(searchRes.assets.length, 1);

    const notifs = await fetch(`${base}/api/v1/notifications`, { headers: authHeaders }).then((r) => r.json());
    assert.ok(notifs.items.length >= 2);

    // RBAC check: second registered user is 'viewer' and cannot execute scans
    const viewerReg = await fetch(`${base}/api/v1/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ username: 'readonly', email: 'ro@unified.local', password: 'Password123!' }),
    }).then((r) => r.json());
    const forbiddenScan = await fetch(`${base}/api/v1/scans`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${viewerReg.token}` },
      body: JSON.stringify({ engine: 'nmap', target: 'localhost' }),
    });
    assert.equal(forbiddenScan.status, 403);

    // Native Host Telemetry & Suricata/Zeek Log Analyzer
    const telemetry = await fetch(`${base}/api/v1/security/telemetry`, { headers: authHeaders }).then((r) => r.json());
    assert.ok(telemetry.hostname && telemetry.cpuCores >= 1);

    const logRes = await fetch(`${base}/api/v1/security/analyze-logs`, {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({ logs: '10.0.0.5 GET /?q=UNION SELECT 1' }),
    }).then((r) => r.json());
    assert.equal(logRes.alertsCount, 1);

    // Native Encrypted Password Vault
    const pwGen = await fetch(`${base}/api/v1/vault/password-generate`, {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({ length: 24 }),
    }).then((r) => r.json());
    assert.equal(pwGen.password.length, 24);

    const vItem = await fetch(`${base}/api/v1/vault/items`, {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({ title: 'DB Root', username: 'postgres', secret: pwGen.password, masterPassphrase: 'vault-key' }),
    }).then((r) => r.json());
    const vDec = await fetch(`${base}/api/v1/vault/items/${vItem.item.id}/decrypt`, {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({ masterPassphrase: 'vault-key' }),
    }).then((r) => r.json());
    assert.equal(vDec.secret, pwGen.password);

    // Native WireGuard Mesh Peer & Built-in AI Assistant
    const peerRes = await fetch(`${base}/api/v1/network/peers`, {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({ hostname: 'laptop-01' }),
    }).then((r) => r.json());
    assert.ok(peerRes.item.mesh_ip.startsWith('100.64.0.'));
    assert.ok(peerRes.privateKey);

    const aiRes = await fetch(`${base}/api/v1/ai/chat`, {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({ prompt: 'CrossModule', useRag: true }),
    }).then((r) => r.json());
    assert.equal(aiRes.connected, true);
    assert.ok(aiRes.reply.includes('CrossModule Node'));

    // API Studio: cURL import + execute with assertions
    const curlParsed = await fetch(`${base}/api/v1/api-studio/import-curl`, {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({ curl: `curl -X GET ${base}/health` }),
    }).then((r) => r.json());
    assert.equal(curlParsed.method, 'GET');

    const apiExec = await fetch(`${base}/api/v1/api-studio/execute`, {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({
        method: 'GET',
        url: `${base}/health`,
        assertions: [{ type: 'status_equals', expected: 200 }, { type: 'body_contains', expected: 'ok' }],
      }),
    }).then((r) => r.json());
    assert.equal(apiExec.status, 200);
    assert.equal(apiExec.assertions.every((a) => a.pass), true);

    // NFC Lab: safe profile creation + unsafe payload rejection + readback verify
    const unsafeNfc = await fetch(`${base}/api/v1/hardware/nfc-profiles`, {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({ name: 'Bad Tag', recordType: 'uri', payload: 'javascript:alert(1)' }),
    });
    assert.equal(unsafeNfc.status, 400);

    const safeNfc = await fetch(`${base}/api/v1/hardware/nfc-profiles`, {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({ name: 'Rack 1 Tag', recordType: 'uri', payload: 'https://unified.local/racks/1' }),
    });
    assert.equal(safeNfc.status, 201);

    const verifyNfc = await fetch(`${base}/api/v1/hardware/nfc-verify`, {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({ expectedPayload: 'https://unified.local/racks/1', actualPayload: 'https://unified.local/racks/1' }),
    }).then((r) => r.json());
    assert.equal(verifyNfc.verified, true);

    // Admin Settings: first registered user is super_admin
    const adminPut = await fetch(`${base}/api/v1/admin/settings`, {
      method: 'PUT',
      headers: authHeaders,
      body: JSON.stringify({ aiRoutingPolicy: 'local_only', retentionDays: 180 }),
    }).then((r) => r.json());
    assert.equal(adminPut.settings.aiRoutingPolicy, 'local_only');
    assert.equal(adminPut.settings.retentionDays, 180);

    // Bidirectional Mobile <-> Server <-> Web Sync
    const bidirPushRes = await fetch(`${base}/api/v1/sync/push`, {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({
        deviceId: 'flutter-mobile',
        mutations: [
          {
            entityTable: 'it_assets',
            entityId: '99',
            operation: 'insert',
            payload: { asset_tag: 'MOB-RACK-99', name: 'Mobile Added Switch', asset_type: 'network' },
          },
          {
            entityTable: 'work_items',
            entityId: '101',
            operation: 'insert',
            payload: { item_type: 'ticket', title: 'Mobile Ticket Sync', priority: 'high' },
          },
        ],
      }),
    }).then((r) => r.json());
    assert.equal(bidirPushRes.accepted, 2);

    const snap = await fetch(`${base}/api/v1/sync/snapshot`, { headers: authHeaders }).then((r) => r.json());
    assert.ok(snap.assets.some((a) => a.asset_tag === 'MOB-RACK-99'));
    assert.ok(snap.workItems.some((w) => w.title === 'Mobile Ticket Sync'));
  } finally {
    await new Promise((resolve) => server.close(resolve));
  }
});
