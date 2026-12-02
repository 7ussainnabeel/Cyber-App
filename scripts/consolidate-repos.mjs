#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { getCombinedCatalog } from '../core/backend/src/registry.js';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, '..');
const MODULES_DIR = path.join(ROOT, 'modules');
const INTEGRATIONS_DIR = path.join(ROOT, 'integrations');

const DOMAIN_SLUGS = {
  'Cybersecurity': 'cybersecurity',
  'Identity & Vault': 'identity-vault',
  'Project & IT Mgmt': 'project-mgmt',
  'IT & Infrastructure': 'it-infrastructure',
  'Comms & Hardware': 'comms-hardware',
  'Knowledge & Docs': 'knowledge-docs',
  'Privacy & Crypto': 'privacy-crypto',
  'Developer & AI': 'developer-ai',
};

const catalog = getCombinedCatalog();
const byDomain = new Map();

for (const item of catalog) {
  const slug = DOMAIN_SLUGS[item.category] || 'other';
  if (!byDomain.has(slug)) byDomain.set(slug, []);
  byDomain.get(slug).push(item);
}

fs.mkdirSync(MODULES_DIR, { recursive: true });
fs.mkdirSync(INTEGRATIONS_DIR, { recursive: true });

for (const [slug, items] of byDomain.entries()) {
  const dir = path.join(MODULES_DIR, slug);
  fs.mkdirSync(dir, { recursive: true });

  const manifest = {
    module: slug,
    repositoryCount: items.length,
    repositories: items.map((i) => ({
      id: i.id,
      name: i.name,
      integrationMode: i.integrationMode,
      composeProfile: i.composeProfile,
      capabilities: i.capabilities,
      upstreamPath: i.localPath,
      commit: i.commit,
      licenseFile: i.licenseFile,
    })),
  };
  fs.writeFileSync(path.join(dir, 'manifest.json'), JSON.stringify(manifest, null, 2) + '\n');

  const indexJs = `// Unified Domain Module: ${slug}
// Consolidates ${items.length} repositories: ${items.map((i) => i.id).join(', ')}
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
export const manifest = JSON.parse(fs.readFileSync(path.join(__dirname, 'manifest.json'), 'utf8'));
export default manifest;
`;
  fs.writeFileSync(path.join(dir, 'index.js'), indexJs);
}

let adapterCount = 0;
for (const item of catalog) {
  const adapterDir = path.join(INTEGRATIONS_DIR, item.id);
  fs.mkdirSync(adapterDir, { recursive: true });
  const adapter = {
    id: item.id,
    name: item.name,
    domainModule: DOMAIN_SLUGS[item.category] || 'other',
    integrationMode: item.integrationMode,
    composeProfile: item.composeProfile,
    endpointUrl: item.endpointUrl,
    healthPath: item.healthPath,
    upstreamPath: item.localPath,
    upstreamUrl: item.upstreamUrl,
    commit: item.commit,
  };
  fs.writeFileSync(path.join(adapterDir, 'adapter.json'), JSON.stringify(adapter, null, 2) + '\n');
  adapterCount += 1;
}

console.log(`Consolidated ${catalog.length} repositories into ${byDomain.size} domain modules (modules/) and ${adapterCount} integration manifests (integrations/).`);
