// Unified Domain Module: comms-hardware
// Consolidates 10 repositories: bitchat, bitchat-android, dolphy, element-android, element-x-ios, mattermost, nextcloud-spreed, rocketchat, synapse, zulip
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
export const manifest = JSON.parse(fs.readFileSync(path.join(__dirname, 'manifest.json'), 'utf8'));
export default manifest;
