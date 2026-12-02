// Unified Domain Module: identity-vault
// Consolidates 5 repositories: 2fauth, bitwarden-server, keepassxc, passbolt, vaultwarden
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
export const manifest = JSON.parse(fs.readFileSync(path.join(__dirname, 'manifest.json'), 'utf8'));
export default manifest;
