import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
export const REPO_ROOT = path.resolve(__dirname, '../../..');
const METADATA_PATH = path.join(REPO_ROOT, 'core/registry/service-metadata.json');
const MANIFEST_PATH = path.join(REPO_ROOT, 'deployment/manifests/acquired-repos.tsv');
const UPSTREAM_DIR = path.join(REPO_ROOT, 'repositories/upstream');

function loadMetadata() {
  try {
    return JSON.parse(fs.readFileSync(METADATA_PATH, 'utf8'));
  } catch {
    return {};
  }
}

function loadManifest() {
  const map = new Map();
  try {
    const raw = fs.readFileSync(MANIFEST_PATH, 'utf8');
    const lines = raw.split(/\r?\n/).filter(Boolean);
    for (let i = 1; i < lines.length; i++) {
      const [id, url, commit, describe, licenseFile, acquiredAt] = lines[i].split('\t');
      if (id) {
        map.set(id.trim(), {
          id: id.trim(),
          upstreamUrl: url || '',
          commit: commit || '',
          describe: describe || '',
          licenseFile: licenseFile || 'none',
          acquiredAt: acquiredAt || '',
        });
      }
    }
  } catch {
    // Manifest optional in container-only runs
  }
  return map;
}

function listUpstreamDirs() {
  try {
    return new Set(
      fs.readdirSync(UPSTREAM_DIR, { withFileTypes: true })
        .filter((d) => d.isDirectory())
        .map((d) => d.name),
    );
  } catch {
    return new Set();
  }
}

function resolveEndpoint(id, meta) {
  const envKey = `SERVICE_${id.toUpperCase().replace(/[^A-Z0-9]/g, '_')}_URL`;
  if (process.env[envKey]) return process.env[envKey];
  if (!meta.defaultPort) return null;
  const host = process.env.SERVICE_HOST || 'localhost';
  return `http://${host}:${meta.defaultPort}`;
}

export function getCombinedCatalog() {
  const metadata = loadMetadata();
  const manifest = loadManifest();
  const dirs = listUpstreamDirs();

  const allIds = new Set([
    ...Object.keys(metadata),
    ...manifest.keys(),
    ...dirs,
  ]);

  const items = [];
  for (const id of [...allIds].sort()) {
    const meta = metadata[id] || {};
    const man = manifest.get(id) || {};
    const presentOnDisk = dirs.has(id);
    const endpointUrl = resolveEndpoint(id, meta);

    items.push({
      id,
      name: meta.name || id,
      category: meta.category || 'Uncategorized',
      description: meta.description || '',
      integrationMode: meta.integrationMode || 'adapter',
      composeProfile: meta.composeProfile || 'core',
      capabilities: meta.capabilities || [],
      upstreamUrl: man.upstreamUrl || '',
      commit: man.commit || '',
      describe: man.describe || '',
      licenseFile: man.licenseFile || 'none',
      acquiredAt: man.acquiredAt || '',
      localPath: presentOnDisk ? `repositories/upstream/${id}` : null,
      presentOnDisk,
      endpointUrl,
      healthPath: meta.healthPath || null,
      status: meta.integrationMode === 'consolidated' || meta.integrationMode === 'native'
        ? 'integrated'
        : endpointUrl
          ? 'configured'
          : 'available',
    });
  }

  return items;
}

export function getCatalogSummary(items = getCombinedCatalog()) {
  const byCategory = {};
  const byMode = {};
  const byProfile = {};
  let onDiskCount = 0;

  for (const item of items) {
    if (item.presentOnDisk) onDiskCount += 1;
    byCategory[item.category] = (byCategory[item.category] || 0) + 1;
    byMode[item.integrationMode] = (byMode[item.integrationMode] || 0) + 1;
    byProfile[item.composeProfile] = (byProfile[item.composeProfile] || 0) + 1;
  }

  return {
    totalRepositories: items.length,
    presentOnDisk: onDiskCount,
    byCategory,
    byMode,
    byProfile,
  };
}

export async function probeServiceHealth(service) {
  if (!service) return { id: null, reachable: false, state: 'not_found' };
  if (!service.endpointUrl || !service.healthPath) {
    return {
      id: service.id,
      reachable: service.presentOnDisk,
      state: service.integrationMode === 'consolidated' ? 'built_in' : service.integrationMode,
      endpointUrl: service.endpointUrl,
    };
  }

  const target = `${service.endpointUrl.replace(/\/$/, '')}${service.healthPath}`;
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 1500);
  try {
    const res = await fetch(target, { signal: controller.signal });
    return {
      id: service.id,
      reachable: res.ok || res.status < 500,
      httpStatus: res.status,
      state: res.ok ? 'healthy' : 'degraded',
      endpointUrl: service.endpointUrl,
    };
  } catch (err) {
    return {
      id: service.id,
      reachable: false,
      state: 'offline',
      endpointUrl: service.endpointUrl,
      detail: err.name === 'AbortError' ? 'timeout' : err.message,
    };
  } finally {
    clearTimeout(timer);
  }
}
