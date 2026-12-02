import crypto from 'node:crypto';
import net from 'node:net';
import os from 'node:os';
import tls from 'node:tls';
import dns from 'node:dns/promises';
import fs from 'node:fs';
import path from 'node:path';
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';
import { REPO_ROOT } from './registry.js';

const execFileAsync = promisify(execFile);
const BASE32_ALPHABET = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

export function decodeBase32(input) {
  const cleaned = String(input || '').toUpperCase().replace(/[^A-Z2-7]/g, '');
  let bits = 0;
  let value = 0;
  const bytes = [];
  for (const ch of cleaned) {
    const idx = BASE32_ALPHABET.indexOf(ch);
    if (idx === -1) continue;
    value = (value << 5) | idx;
    bits += 5;
    if (bits >= 8) {
      bytes.push((value >>> (bits - 8)) & 0xff);
      bits -= 8;
    }
  }
  return Buffer.from(bytes);
}

export function generateTotp(secretBase32, { digits = 6, period = 30, timestampMs = Date.now() } = {}) {
  const key = decodeBase32(secretBase32);
  if (key.length === 0) throw new Error('Invalid Base32 TOTP secret');
  const counter = Math.floor(timestampMs / 1000 / period);
  const buf = Buffer.alloc(8);
  buf.writeBigUInt64BE(BigInt(counter));
  const hmac = crypto.createHmac('sha1', key).update(buf).digest();
  const offset = hmac[hmac.length - 1] & 0x0f;
  const codeInt =
    ((hmac[offset] & 0x7f) << 24) |
    ((hmac[offset + 1] & 0xff) << 16) |
    ((hmac[offset + 2] & 0xff) << 8) |
    (hmac[offset + 3] & 0xff);
  const code = String(codeInt % 10 ** digits).padStart(digits, '0');
  const remainingSeconds = period - (Math.floor(timestampMs / 1000) % period);
  return { code, remainingSeconds, period, digits };
}

export function isValidScanTarget(target) {
  const trimmed = String(target || '').trim();
  if (!trimmed || trimmed.length > 255) return false;
  if (/[;&|`$(){}[\]<>\\'"\s]/.test(trimmed)) return false;
  return /^[a-zA-Z0-9._:/-]+$/.test(trimmed);
}

async function probeTcpPort(host, port, timeoutMs = 800) {
  return new Promise((resolve) => {
    const socket = new net.Socket();
    let settled = false;
    const finish = (open) => {
      if (settled) return;
      settled = true;
      socket.destroy();
      resolve({ port, open });
    };
    socket.setTimeout(timeoutMs);
    socket.on('connect', () => finish(true));
    socket.on('timeout', () => finish(false));
    socket.on('error', () => finish(false));
    socket.connect(port, host);
  });
}

// Gitleaks-compatible secret scanner
const SECRET_RULES = [
  { id: 'aws-access-key', severity: 'critical', regex: /\bAKIA[0-9A-Z]{16}\b/g, desc: 'AWS Access Key ID' },
  { id: 'github-token', severity: 'critical', regex: /\bgh[pousr]_[A-Za-z0-9_]{20,}\b/g, desc: 'GitHub Personal/OAuth Token' },
  { id: 'private-key', severity: 'critical', regex: /-----BEGIN (?:RSA |EC |OPENSSH |PGP )?PRIVATE KEY-----/g, desc: 'Private Key Header' },
  { id: 'jwt-token', severity: 'medium', regex: /\beyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\b/g, desc: 'Hardcoded JWT' },
  { id: 'generic-secret', severity: 'high', regex: /(?:password|secret|api_key|apikey|token)\s*[:=]\s*['"][^'"]{8,}['"]/gi, desc: 'Hardcoded Credential/Secret' },
];

export function scanSecrets(text) {
  const content = String(text || '');
  const lines = content.split(/\r?\n/);
  const matches = [];
  lines.forEach((line, idx) => {
    for (const rule of SECRET_RULES) {
      rule.regex.lastIndex = 0;
      const found = line.match(rule.regex);
      if (found) {
        for (const m of found) {
          matches.push({
            ruleId: rule.id,
            severity: rule.severity,
            description: rule.desc,
            line: idx + 1,
            redactedMatch: m.length > 10 ? `${m.slice(0, 4)}***${m.slice(-3)}` : '***',
          });
        }
      }
    }
  });
  return matches;
}

// Trivy + MobSF local manifest/SBOM auditor
export function scanLocalSbomAndMobile() {
  const results = { packages: [], mobilePermissions: [], warnings: [] };
  try {
    const pkg = JSON.parse(fs.readFileSync(path.join(REPO_ROOT, 'core/backend/package.json'), 'utf8'));
    for (const [name, ver] of Object.entries({ ...(pkg.dependencies || {}), ...(pkg.devDependencies || {}) })) {
      results.packages.push({ ecosystem: 'npm', name, version: ver });
    }
  } catch { /* optional */ }

  const manifestPath = path.join(REPO_ROOT, 'apps/mobile/android/app/src/main/AndroidManifest.xml');
  if (fs.existsSync(manifestPath)) {
    const xml = fs.readFileSync(manifestPath, 'utf8');
    const perms = [...xml.matchAll(/android:name="(android\.permission\.[^"]+)"/g)].map((m) => m[1]);
    results.mobilePermissions = perms;
    if (xml.includes('android:usesCleartextTraffic="true"')) {
      results.warnings.push({ engine: 'mobsf', severity: 'medium', title: 'AndroidManifest allows cleartext HTTP traffic' });
    }
  }
  return results;
}

// OWASP ZAP / Nuclei-style HTTP security header inspector
export async function inspectWebSecurity(targetUrl) {
  const normalized = /^https?:\/\//i.test(targetUrl) ? targetUrl : `http://${targetUrl}`;
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 3000);
  try {
    const res = await fetch(normalized, { method: 'GET', signal: controller.signal });
    const headers = Object.fromEntries(res.headers.entries());
    const required = [
      'content-security-policy',
      'x-content-type-options',
      'x-frame-options',
      'strict-transport-security',
      'referrer-policy',
    ];
    const missingHeaders = required.filter((h) => !headers[h]);
    return {
      url: normalized,
      status: res.status,
      missingHeaders,
      presentHeaders: required.filter((h) => Boolean(headers[h])),
      server: headers.server || null,
    };
  } finally {
    clearTimeout(timer);
  }
}

export async function runAuthorizedScan(engine, target, extra = {}) {
  const allowedEngines = new Set(['nmap', 'trivy', 'nuclei', 'gitleaks', 'zap', 'mobsf', 'wazuh', 'greenbone']);
  if (!allowedEngines.has(engine)) throw new Error(`Unsupported scan engine: ${engine}`);
  if (!isValidScanTarget(target)) throw new Error('Invalid scan target format');

  if (engine === 'nmap') {
    const hostOnly = target.replace(/^https?:\/\//, '').split('/')[0].split(':')[0];
    const commonPorts = [22, 80, 443, 3000, 5432, 6379, 8080, 11434];
    let engineVersion = 'builtin_tcp_probe';
    try {
      const { stdout } = await execFileAsync('nmap', ['--version'], { timeout: 1500 });
      engineVersion = stdout.split('\n')[0] || 'nmap';
    } catch { /* fallback to built-in TCP probe */ }
    const probes = await Promise.all(commonPorts.map((p) => probeTcpPort(hostOnly, p)));
    const openPorts = probes.filter((p) => p.open).map((p) => p.port);
    return {
      status: 'completed',
      summary: { mode: 'hybrid_tcp_probe', engineVersion, target: hostOnly, openPorts, checkedPorts: commonPorts },
      findings: [],
    };
  }

  if (engine === 'gitleaks') {
    const matches = scanSecrets(extra.content || '');
    return {
      status: 'completed',
      summary: { mode: 'builtin_secret_scan', target, matchesCount: matches.length, matches },
      findings: matches.map((m) => ({
        sourceEngine: 'gitleaks',
        severity: m.severity,
        title: `${m.description} detected on line ${m.line}`,
        description: `Redacted value: ${m.redactedMatch}`,
      })),
    };
  }

  if (engine === 'trivy' || engine === 'mobsf') {
    const audit = scanLocalSbomAndMobile();
    return {
      status: 'completed',
      summary: { mode: 'builtin_sbom_manifest_audit', target, ...audit },
      findings: audit.warnings,
    };
  }

  if (engine === 'zap' || engine === 'nuclei') {
    try {
      const web = await inspectWebSecurity(target);
      return {
        status: 'completed',
        summary: { mode: 'builtin_http_security_audit', ...web },
        findings: web.missingHeaders.map((h) => ({
          sourceEngine: engine,
          severity: 'low',
          title: `Missing security header: ${h}`,
          description: `Target ${web.url} did not return ${h}`,
        })),
      };
    } catch (err) {
      return {
        status: 'queued',
        summary: { mode: 'worker_dispatch', engine, target, note: `HTTP probe failed (${err.message}); queued for ${engine} container` },
        findings: [],
      };
    }
  }

  return {
    status: 'queued',
    summary: { mode: 'worker_dispatch', engine, target, note: `Queued for ${engine} worker container` },
    findings: [],
  };
}

// OpenSSL-compatible TLS inspector & keypair generator
export async function inspectTlsCertificate(host, port = 443) {
  if (!isValidScanTarget(host)) throw new Error('Invalid host');
  const cleanHost = host.replace(/^https?:\/\//, '').split('/')[0].split(':')[0];
  return new Promise((resolve, reject) => {
    const socket = tls.connect({ host: cleanHost, port: Number(port), servername: cleanHost, rejectUnauthorized: false }, () => {
      const cert = socket.getPeerCertificate();
      const protocol = socket.getProtocol();
      const cipher = socket.getCipher();
      socket.end();
      if (!cert || !cert.subject) {
        return reject(new Error('No peer certificate returned'));
      }
      const validToMs = Date.parse(cert.valid_to);
      const daysRemaining = Number.isFinite(validToMs) ? Math.floor((validToMs - Date.now()) / 86400000) : null;
      resolve({
        host: cleanHost,
        port: Number(port),
        protocol,
        cipher: cipher?.name || null,
        subject: cert.subject,
        issuer: cert.issuer,
        validFrom: cert.valid_from,
        validTo: cert.valid_to,
        daysRemaining,
        fingerprint256: cert.fingerprint256,
        subjectAltName: cert.subjectaltname || null,
      });
    });
    socket.setTimeout(3000, () => {
      socket.destroy();
      reject(new Error('TLS handshake timed out'));
    });
    socket.on('error', reject);
  });
}

export function generateKeyPair(algorithm = 'ed25519') {
  if (algorithm === 'ed25519') {
    return crypto.generateKeyPairSync('ed25519', {
      publicKeyEncoding: { type: 'spki', format: 'pem' },
      privateKeyEncoding: { type: 'pkcs8', format: 'pem' },
    });
  }
  if (algorithm === 'ecdsa') {
    return crypto.generateKeyPairSync('ec', {
      namedCurve: 'prime256v1',
      publicKeyEncoding: { type: 'spki', format: 'pem' },
      privateKeyEncoding: { type: 'pkcs8', format: 'pem' },
    });
  }
  return crypto.generateKeyPairSync('rsa', {
    modulusLength: 2048,
    publicKeyEncoding: { type: 'spki', format: 'pem' },
    privateKeyEncoding: { type: 'pkcs8', format: 'pem' },
  });
}

// age / Cryptomator-style authenticated encryption (AES-256-GCM + scrypt)
export function encryptTextWithPassphrase(plaintext, passphrase) {
  if (!passphrase || passphrase.length < 4) throw new Error('Passphrase must be at least 4 characters');
  const salt = crypto.randomBytes(16);
  const iv = crypto.randomBytes(12);
  const key = crypto.scryptSync(passphrase, salt, 32);
  const cipher = crypto.createCipheriv('aes-256-gcm', key, iv);
  const encrypted = Buffer.concat([cipher.update(String(plaintext), 'utf8'), cipher.final()]);
  const tag = cipher.getAuthTag();
  return `UP-AGE-V1:${salt.toString('base64')}:${iv.toString('base64')}:${tag.toString('base64')}:${encrypted.toString('base64')}`;
}

export function decryptTextWithPassphrase(envelope, passphrase) {
  const parts = String(envelope || '').trim().split(':');
  if (parts.length !== 5 || parts[0] !== 'UP-AGE-V1') throw new Error('Invalid encrypted envelope format');
  const [, saltB64, ivB64, tagB64, dataB64] = parts;
  const key = crypto.scryptSync(passphrase, Buffer.from(saltB64, 'base64'), 32);
  const decipher = crypto.createDecipheriv('aes-256-gcm', key, Buffer.from(ivB64, 'base64'));
  decipher.setAuthTag(Buffer.from(tagB64, 'base64'));
  const decrypted = Buffer.concat([decipher.update(Buffer.from(dataB64, 'base64')), decipher.final()]);
  return decrypted.toString('utf8');
}

// Pi-hole / DNS inspector
export async function lookupDns(domain, type = 'A') {
  if (!isValidScanTarget(domain)) throw new Error('Invalid domain');
  const allowed = new Set(['A', 'AAAA', 'MX', 'TXT', 'NS', 'CNAME']);
  const rrtype = String(type || 'A').toUpperCase();
  if (!allowed.has(rrtype)) throw new Error(`Unsupported DNS record type: ${rrtype}`);
  const records = await dns.resolve(domain, rrtype);
  return { domain, type: rrtype, records };
}

// Dolphy / NFC NDEF payload parser & safety validator
export function parseNdefPayload(rawText) {
  const text = String(rawText || '').trim();
  if (text.length > 4096) throw new Error('NDEF payload exceeds 4096 byte safety limit');
  let kind = 'text';
  let risk = 'low';
  if (/^https?:\/\//i.test(text)) {
    kind = 'uri';
    risk = /^http:\/\//i.test(text) ? 'medium' : 'low';
  } else if (/^WIFI:/i.test(text)) {
    kind = 'wifi_config';
    risk = 'medium';
  } else if (/^BEGIN:VCARD/i.test(text)) {
    kind = 'vcard';
  } else if (/^(javascript|data|file):/i.test(text)) {
    kind = 'blocked_scheme';
    risk = 'high';
  }
  return {
    kind,
    risk,
    byteLength: Buffer.byteLength(text, 'utf8'),
    safeToOpen: risk !== 'high',
    preview: text.slice(0, 256),
  };
}

export async function queryAiAssistant(prompt, model = process.env.OLLAMA_MODEL || 'llama3.2', ragContext = '') {
  const ollamaUrl = process.env.SERVICE_OLLAMA_URL || `http://${process.env.SERVICE_HOST || 'localhost'}:11434`;
  const fullPrompt = ragContext ? `Context from Unified Platform:\n${ragContext}\n\nUser Question:\n${prompt}` : prompt;
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 5000);
  try {
    const res = await fetch(`${ollamaUrl.replace(/\/$/, '')}/api/generate`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ model, prompt: fullPrompt, stream: false }),
      signal: controller.signal,
    });
    if (!res.ok) {
      return {
        connected: false,
        provider: 'ollama',
        model,
        ragApplied: Boolean(ragContext),
        reply: `Ollama returned HTTP ${res.status}. Ensure model "${model}" is pulled.`,
      };
    }
    const data = await res.json();
    return {
      connected: true,
      provider: 'ollama',
      model: data.model || model,
      ragApplied: Boolean(ragContext),
      reply: data.response || '',
    };
  } catch (err) {
    return {
      connected: false,
      provider: 'ollama',
      model,
      ragApplied: Boolean(ragContext),
      reply: `Local Ollama endpoint (${ollamaUrl}) is offline (${err.message}). Start AI profile with "./unified-platform.sh --profile ai start".${ragContext ? `\n\n[Matched Local RAG Context]\n${ragContext}` : ''}`,
    };
  } finally {
    clearTimeout(timer);
  }
}

// Wazuh / Velociraptor native host telemetry & EDR posture
export function getHostTelemetry() {
  const totalMem = os.totalmem();
  const freeMem = os.freemem();
  const usedMem = totalMem - freeMem;
  const ifaces = os.networkInterfaces();
  const ips = [];
  for (const [name, list] of Object.entries(ifaces)) {
    for (const entry of list || []) {
      if (!entry.internal) ips.push({ iface: name, family: entry.family, address: entry.address });
    }
  }
  return {
    hostname: os.hostname(),
    platform: `${os.platform()} ${os.release()}`,
    arch: os.arch(),
    uptimeSeconds: Math.floor(os.uptime()),
    cpuCores: os.cpus().length,
    loadAvg: os.loadavg(),
    memory: {
      totalMb: Math.round(totalMem / 1024 / 1024),
      usedMb: Math.round(usedMem / 1024 / 1024),
      usedPercent: Math.round((usedMem / totalMem) * 100),
    },
    interfaces: ips,
    pid: process.pid,
    nodeVersion: process.version,
  };
}

// Suricata / Zeek native log & IDS pattern analyzer
const LOG_SIGNATURES = [
  { id: 'sqli', severity: 'critical', name: 'SQL Injection Attempt', regex: /(?:union\s+select|or\s+1=1|sleep\(|benchmark\(|information_schema)/i },
  { id: 'xss', severity: 'high', name: 'XSS Payload', regex: /(?:<script|onerror=|onload=|javascript:)/i },
  { id: 'path-traversal', severity: 'high', name: 'Path Traversal', regex: /(?:\.\.\/|\.\.\\|\/etc\/passwd)/i },
  { id: 'scanner-ua', severity: 'medium', name: 'Security Scanner / Probe', regex: /(?:sqlmap|nikto|nuclei|nmap|masscan|gobuster)/i },
  { id: 'auth-fail', severity: 'medium', name: 'Auth Failure / Brute Force', regex: /\b(?:401|403|failed password|invalid user|authentication failure)\b/i },
];

export function analyzeSecurityLogs(logText) {
  const lines = String(logText || '').split(/\r?\n/).filter(Boolean);
  const alerts = [];
  const ipCounts = new Map();
  const ipRegex = /\b(?:\d{1,3}\.){3}\d{1,3}\b/g;

  lines.forEach((line, idx) => {
    for (const ip of line.match(ipRegex) || []) {
      ipCounts.set(ip, (ipCounts.get(ip) || 0) + 1);
    }
    for (const sig of LOG_SIGNATURES) {
      if (sig.regex.test(line)) {
        alerts.push({ line: idx + 1, ruleId: sig.id, severity: sig.severity, name: sig.name, excerpt: line.slice(0, 140) });
      }
    }
  });

  const topIps = [...ipCounts.entries()]
    .sort((a, b) => b[1] - a[1])
    .slice(0, 10)
    .map(([ip, count]) => ({ ip, count }));

  return { linesAnalyzed: lines.length, alertsCount: alerts.length, alerts, topIps };
}

// Headscale native WireGuard X25519 keypair generator
export function generateWireGuardKeypair() {
  const { publicKey, privateKey } = crypto.generateKeyPairSync('x25519', {
    publicKeyEncoding: { type: 'spki', format: 'der' },
    privateKeyEncoding: { type: 'pkcs8', format: 'der' },
  });
  return {
    publicKey: publicKey.subarray(-32).toString('base64'),
    privateKey: privateKey.subarray(-32).toString('base64'),
  };
}

// Vaultwarden / KeePassXC native password generator & strength scorer
export function generateStrongPassword(length = 20) {
  const len = Math.max(8, Math.min(64, Number(length) || 20));
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@#$%^&*-_=+';
  const bytes = crypto.randomBytes(len);
  let out = '';
  for (let i = 0; i < len; i++) {
    out += chars[bytes[i] % chars.length];
  }
  return { password: out, length: len, strength: scorePasswordStrength(out) };
}

export function scorePasswordStrength(pw) {
  const s = String(pw || '');
  let pool = 0;
  if (/[a-z]/.test(s)) pool += 26;
  if (/[A-Z]/.test(s)) pool += 26;
  if (/[0-9]/.test(s)) pool += 10;
  if (/[^a-zA-Z0-9]/.test(s)) pool += 32;
  const entropyBits = pool > 0 ? Math.round(s.length * Math.log2(pool)) : 0;
  const rating = entropyBits >= 80 ? 'strong' : entropyBits >= 50 ? 'fair' : 'weak';
  return { entropyBits, rating };
}

// Native in-app AI/RAG assistant (works 100% offline without external Ollama container)
export function synthesizeNativeAssistantReply(prompt, searchResults) {
  const sections = [];
  if (searchResults.assets?.length) {
    sections.push(`IT Assets (${searchResults.assets.length}): ${searchResults.assets.map((a) => `${a.asset_tag} (${a.name})`).join(', ')}`);
  }
  if (searchResults.findings?.length) {
    sections.push(`Security Findings (${searchResults.findings.length}): ${searchResults.findings.map((f) => `[${f.severity}] ${f.title}`).join('; ')}`);
  }
  if (searchResults.workItems?.length) {
    sections.push(`Work Items/Incidents (${searchResults.workItems.length}): ${searchResults.workItems.map((w) => `[${w.status}] ${w.title}`).join('; ')}`);
  }
  if (searchResults.knowledge?.length) {
    sections.push(`Knowledge Runbooks (${searchResults.knowledge.length}): ${searchResults.knowledge.map((k) => `${k.title}: ${k.content.slice(0, 100)}`).join(' | ')}`);
  }
  if (searchResults.repositories?.length) {
    sections.push(`Matched Modules (${searchResults.repositories.length}): ${searchResults.repositories.slice(0, 6).map((r) => r.name).join(', ')}`);
  }
  if (sections.length === 0) {
    return `Unified Assistant (Built-in Mode) analyzed "${prompt}". No matching records were found in Assets, Findings, Incidents, or Knowledge. Try searching for a specific asset tag, CVE, module (e.g. wazuh, rackline, vaultwarden), or add a Knowledge article first.`;
  }
  return `Unified Assistant (Built-in RAG Synthesis) for "${prompt}":\n\n${sections.map((s) => `• ${s}`).join('\n')}`;
}

export function parseCurlCommand(curlText) {
  const raw = String(curlText || '').trim();
  if (!raw) throw new Error('Empty cURL command');

  let method = 'GET';
  const methodMatch = raw.match(/(?:-X|--request)\s+['"]?([A-Z]+)['"]?/i);
  if (methodMatch) method = methodMatch[1].toUpperCase();

  const headers = {};
  const headerRegex = /(?:-H|--header)\s+['"]([^'"]+)['"]/g;
  let hMatch;
  while ((hMatch = headerRegex.exec(raw)) !== null) {
    const idx = hMatch[1].indexOf(':');
    if (idx > 0) {
      headers[hMatch[1].slice(0, idx).trim()] = hMatch[1].slice(idx + 1).trim();
    }
  }

  let body = '';
  const dataMatch = raw.match(/(?:-d|--data|--data-raw|--data-binary)\s+(['"])([\s\S]*?)\1/);
  if (dataMatch) {
    body = dataMatch[2];
    if (!methodMatch) method = 'POST';
  }

  const urlMatch = raw.match(/https?:\/\/[^\s'"]+/i);
  if (!urlMatch) throw new Error('No valid http(s) URL found in cURL command');

  return { method, url: urlMatch[0], headers, body };
}

export function verifyNfcReadback(expectedPayload, actualPayload) {
  const expected = String(expectedPayload ?? '');
  const actual = String(actualPayload ?? '');
  const expectedParsed = parseNdefPayload(expected);
  const actualParsed = parseNdefPayload(actual);
  const matched = expected === actual;
  return {
    verified: matched && expectedParsed.safeToOpen && actualParsed.safeToOpen,
    exactMatch: matched,
    expectedBytes: Buffer.byteLength(expected, 'utf8'),
    actualBytes: Buffer.byteLength(actual, 'utf8'),
    risk: actualParsed.risk,
    safeToOpen: actualParsed.safeToOpen,
  };
}

export async function runApiStudioRequest({ method = 'GET', url, headers = {}, body = '', assertions = [] }) {
  const allowedMethods = new Set(['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'HEAD', 'OPTIONS']);
  const upperMethod = String(method).toUpperCase();
  if (!allowedMethods.has(upperMethod)) {
    throw new Error(`Unsupported HTTP method: ${upperMethod}`);
  }
  const parsedUrl = new URL(url);
  if (!['http:', 'https:'].includes(parsedUrl.protocol)) {
    throw new Error('Only http:// and https:// URLs are permitted');
  }

  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 10000);
  const started = Date.now();
  try {
    const init = {
      method: upperMethod,
      headers: { ...headers },
      signal: controller.signal,
    };
    if (!['GET', 'HEAD'].includes(upperMethod) && body !== undefined && body !== '') {
      init.body = typeof body === 'string' ? body : JSON.stringify(body);
    }
    const res = await fetch(parsedUrl.toString(), init);
    const text = upperMethod === 'HEAD' ? '' : await res.text();
    const durationMs = Date.now() - started;
    const responseHeaders = Object.fromEntries(res.headers.entries());

    const assertionResults = (Array.isArray(assertions) ? assertions : []).map((rule) => {
      if (rule.type === 'status_equals') {
        const pass = res.status === Number(rule.expected);
        return { ...rule, pass, actual: res.status };
      }
      if (rule.type === 'body_contains') {
        const pass = text.includes(String(rule.expected ?? ''));
        return { ...rule, pass };
      }
      if (rule.type === 'max_latency_ms') {
        const pass = durationMs <= Number(rule.expected);
        return { ...rule, pass, actual: durationMs };
      }
      return { ...rule, pass: false, error: 'Unknown assertion type' };
    });

    return {
      status: res.status,
      statusText: res.statusText,
      durationMs,
      sizeBytes: Buffer.byteLength(text, 'utf8'),
      headers: responseHeaders,
      body: text,
      assertions: assertionResults,
    };
  } finally {
    clearTimeout(timeout);
  }
}
