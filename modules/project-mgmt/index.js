// Unified Domain Module: project-mgmt
// Consolidates 9 repositories: kanboard, leantime, openproject, plane, redmine, taiga, vikunja, wekan, worklenz
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
export const manifest = JSON.parse(fs.readFileSync(path.join(__dirname, 'manifest.json'), 'utf8'));
export default manifest;
