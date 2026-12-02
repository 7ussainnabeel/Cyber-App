// Unified Domain Module: knowledge-docs
// Consolidates 10 repositories: affine, appflowy, bookstack, docmost, drawio-desktop, kiwix, kolibri, nextcloud, project-nomad, wikijs
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
export const manifest = JSON.parse(fs.readFileSync(path.join(__dirname, 'manifest.json'), 'utf8'));
export default manifest;
