// Unified Domain Module: it-infrastructure
// Consolidates 9 repositories: frappe-hrms, freescout, glpi, headscale, orangehrm, pi-hole, rackline, snipe-it, zammad
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
export const manifest = JSON.parse(fs.readFileSync(path.join(__dirname, 'manifest.json'), 'utf8'));
export default manifest;
