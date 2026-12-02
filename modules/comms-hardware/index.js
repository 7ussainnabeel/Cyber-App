// Unified Domain Module: comms-hardware
// Consolidates 12 repositories: bitchat, bitchat-android, dolphy, element-android, element-x-ios, mattermost, mattermost-mobile, nextcloud-spreed, rocketchat, synapse, zulip, zulip-mobile
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
export const manifest = JSON.parse(fs.readFileSync(path.join(__dirname, 'manifest.json'), 'utf8'));
export default manifest;
