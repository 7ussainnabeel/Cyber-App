// Unified Domain Module: cybersecurity
// Consolidates 13 repositories: gitleaks, greenbone, mobsf, nmap, nuclei, suricata, thehive, timesketch, trivy, velociraptor, wazuh, zap, zeek
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
export const manifest = JSON.parse(fs.readFileSync(path.join(__dirname, 'manifest.json'), 'utf8'));
export default manifest;
