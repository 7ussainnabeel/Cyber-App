import 'package:sqflite/sqflite.dart';
import '../database/unified_db.dart';

class ServiceEntry {
  final String id;
  final String name;
  final String category;
  final String upstreamUrl;
  final String executionMode;
  final String notes;

  const ServiceEntry({
    required this.id,
    required this.name,
    required this.category,
    required this.upstreamUrl,
    required this.executionMode,
    required this.notes,
  });
}

/// Complete catalog of all GitHub services from docs/repository-manifest.md.
const List<ServiceEntry> kServiceCatalog = [
  // Cybersecurity & Network Security
  ServiceEntry(id: 'wazuh', name: 'Wazuh', category: 'Cybersecurity', upstreamUrl: 'https://github.com/wazuh/wazuh', executionMode: 'remote_api', notes: 'SIEM, endpoint security & alerts'),
  ServiceEntry(id: 'suricata', name: 'Suricata', category: 'Cybersecurity', upstreamUrl: 'https://github.com/OISF/suricata', executionMode: 'remote_api', notes: 'Network IDS/IPS'),
  ServiceEntry(id: 'zeek', name: 'Zeek', category: 'Cybersecurity', upstreamUrl: 'https://github.com/zeek/zeek', executionMode: 'remote_api', notes: 'Network traffic & protocol analysis'),
  ServiceEntry(id: 'nmap', name: 'Nmap', category: 'Cybersecurity', upstreamUrl: 'https://github.com/nmap/nmap', executionMode: 'hybrid', notes: 'Local TCP/DNS inspector + remote Nmap worker'),
  ServiceEntry(id: 'greenbone', name: 'Greenbone / OpenVAS', category: 'Cybersecurity', upstreamUrl: 'https://github.com/greenbone', executionMode: 'remote_api', notes: 'Vulnerability assessment'),
  ServiceEntry(id: 'zap', name: 'OWASP ZAP', category: 'Cybersecurity', upstreamUrl: 'https://github.com/zaproxy/zaproxy', executionMode: 'remote_api', notes: 'Authorized web app security testing'),
  ServiceEntry(id: 'nuclei', name: 'Nuclei', category: 'Cybersecurity', upstreamUrl: 'https://github.com/projectdiscovery/nuclei', executionMode: 'remote_api', notes: 'Template-based vulnerability scanning'),
  ServiceEntry(id: 'trivy', name: 'Trivy', category: 'Cybersecurity', upstreamUrl: 'https://github.com/aquasecurity/trivy', executionMode: 'remote_api', notes: 'Container, FS & SBOM vulnerability scanner'),
  ServiceEntry(id: 'gitleaks', name: 'Gitleaks', category: 'Cybersecurity', upstreamUrl: 'https://github.com/gitleaks/gitleaks', executionMode: 'remote_api', notes: 'Secret scanning'),
  ServiceEntry(id: 'velociraptor', name: 'Velociraptor', category: 'Cybersecurity', upstreamUrl: 'https://github.com/Velocidex/velociraptor', executionMode: 'remote_api', notes: 'Endpoint forensics & DFIR'),
  ServiceEntry(id: 'thehive', name: 'TheHive', category: 'Cybersecurity', upstreamUrl: 'https://github.com/TheHive-Project/TheHive', executionMode: 'remote_api', notes: 'Security incident response'),
  ServiceEntry(id: 'timesketch', name: 'Timesketch', category: 'Cybersecurity', upstreamUrl: 'https://github.com/google/timesketch', executionMode: 'remote_api', notes: 'Forensic timeline analysis'),
  ServiceEntry(id: 'mobsf', name: 'MobSF', category: 'Mobile Security', upstreamUrl: 'https://github.com/MobSF/Mobile-Security-Framework-MobSF', executionMode: 'remote_api', notes: 'Mobile static/dynamic analysis'),

  // Identity, Passwords & MFA
  ServiceEntry(id: 'vaultwarden', name: 'Vaultwarden', category: 'Identity & Vault', upstreamUrl: 'https://github.com/dani-garcia/vaultwarden', executionMode: 'hybrid', notes: 'Local vault + remote Bitwarden sync'),
  ServiceEntry(id: 'bitwarden', name: 'Bitwarden Server', category: 'Identity & Vault', upstreamUrl: 'https://github.com/bitwarden/server.git', executionMode: 'remote_api', notes: 'Enterprise Bitwarden server'),
  ServiceEntry(id: 'bitwarden_clients', name: 'Bitwarden Clients', category: 'Identity & Vault', upstreamUrl: 'https://github.com/bitwarden/clients.git', executionMode: 'hybrid', notes: 'Bitwarden client reference & autofill'),
  ServiceEntry(id: 'passbolt', name: 'Passbolt', category: 'Identity & Vault', upstreamUrl: 'https://github.com/Passbolt/passbolt_api', executionMode: 'remote_api', notes: 'Team password manager'),
  ServiceEntry(id: 'psono', name: 'Psono', category: 'Identity & Vault', upstreamUrl: 'https://github.com/psono', executionMode: 'remote_api', notes: 'Password manager'),
  ServiceEntry(id: 'authentik', name: 'Authentik', category: 'Identity & Vault', upstreamUrl: 'https://github.com/goauthentik/authentik', executionMode: 'remote_api', notes: 'OIDC/SAML SSO & MFA'),
  ServiceEntry(id: 'keycloak', name: 'Keycloak', category: 'Identity & Vault', upstreamUrl: 'https://github.com/keycloak', executionMode: 'remote_api', notes: 'Enterprise IAM'),
  ServiceEntry(id: 'authelia', name: 'Authelia', category: 'Identity & Vault', upstreamUrl: 'https://github.com/authelia/authelia', executionMode: 'remote_api', notes: 'Lightweight 2FA/SSO'),
  ServiceEntry(id: 'kanidm', name: 'Kanidm', category: 'Identity & Vault', upstreamUrl: 'https://github.com/kanidm/kanidm', executionMode: 'remote_api', notes: 'Rust identity server'),
  ServiceEntry(id: 'keepassxc', name: 'KeePassXC', category: 'Identity & Vault', upstreamUrl: 'https://github.com/keepassxreboot/keepassxc', executionMode: 'hybrid', notes: 'Offline vault compatibility'),
  ServiceEntry(id: '2fauth', name: '2FAuth', category: 'Identity & Vault', upstreamUrl: 'https://github.com/Bubka/2FAuth.git', executionMode: 'local_native', notes: 'Built-in RFC 6238 TOTP generator + sync'),

  // Project Management
  ServiceEntry(id: 'openproject', name: 'OpenProject', category: 'Project & IT Mgmt', upstreamUrl: 'https://github.com/opf/openproject', executionMode: 'remote_api', notes: 'Project management'),
  ServiceEntry(id: 'vikunja', name: 'Vikunja', category: 'Project & IT Mgmt', upstreamUrl: 'https://github.com/go-vikunja/vikunja', executionMode: 'hybrid', notes: 'Tasks & projects'),
  ServiceEntry(id: 'taiga', name: 'Taiga', category: 'Project & IT Mgmt', upstreamUrl: 'https://github.com/taigaio/taiga', executionMode: 'remote_api', notes: 'Agile PM'),
  ServiceEntry(id: 'leantime', name: 'Leantime', category: 'Project & IT Mgmt', upstreamUrl: 'https://github.com/Leantime/leantime', executionMode: 'remote_api', notes: 'Strategy & PM'),
  ServiceEntry(id: 'plane', name: 'Plane', category: 'Project & IT Mgmt', upstreamUrl: 'https://github.com/makeplane/plane', executionMode: 'hybrid', notes: 'Issue & sprint tracking'),
  ServiceEntry(id: 'kanboard', name: 'Kanboard', category: 'Project & IT Mgmt', upstreamUrl: 'https://github.com/kanboard/kanboard', executionMode: 'remote_api', notes: 'Minimal Kanban'),
  ServiceEntry(id: 'wekan', name: 'WeKan', category: 'Project & IT Mgmt', upstreamUrl: 'https://github.com/wekan/wekan', executionMode: 'remote_api', notes: 'Kanban board'),
  ServiceEntry(id: 'redmine', name: 'Redmine', category: 'Project & IT Mgmt', upstreamUrl: 'https://github.com/redmine/redmine', executionMode: 'remote_api', notes: 'Issue tracking'),
  ServiceEntry(id: 'worklenz', name: 'Worklenz', category: 'Project & IT Mgmt', upstreamUrl: 'https://github.com/Worklenz/worklenz', executionMode: 'remote_api', notes: 'Resource & PM'),

  // IT Management & Infrastructure
  ServiceEntry(id: 'snipeit', name: 'Snipe-IT', category: 'IT & Infrastructure', upstreamUrl: 'https://github.com/snipe/snipe-it', executionMode: 'hybrid', notes: 'IT asset management'),
  ServiceEntry(id: 'glpi', name: 'GLPI', category: 'IT & Infrastructure', upstreamUrl: 'https://github.com/glpi-project/glpi', executionMode: 'remote_api', notes: 'ITSM & assets'),
  ServiceEntry(id: 'zammad', name: 'Zammad', category: 'IT & Infrastructure', upstreamUrl: 'https://github.com/zammad/zammad', executionMode: 'hybrid', notes: 'Helpdesk & ticketing'),
  ServiceEntry(id: 'freescout', name: 'FreeScout', category: 'IT & Infrastructure', upstreamUrl: 'https://github.com/freescout/freescout', executionMode: 'remote_api', notes: 'Lightweight helpdesk'),
  ServiceEntry(id: 'orangehrm', name: 'OrangeHRM', category: 'IT & Infrastructure', upstreamUrl: 'https://github.com/orangehrm/orangehrm', executionMode: 'remote_api', notes: 'HR management'),
  ServiceEntry(id: 'frappe_hrms', name: 'Frappe HRMS', category: 'IT & Infrastructure', upstreamUrl: 'https://github.com/frappe/hrms', executionMode: 'remote_api', notes: 'HR & operations'),
  ServiceEntry(id: 'rackline', name: 'Rackline', category: 'IT & Infrastructure', upstreamUrl: 'https://github.com/7assanyahya/rackline', executionMode: 'hybrid', notes: 'Rack & datacenter management'),
  ServiceEntry(id: 'pihole', name: 'Pi-hole', category: 'IT & Infrastructure', upstreamUrl: 'https://github.com/pi-hole/pi-hole', executionMode: 'remote_api', notes: 'DNS sinkhole'),
  ServiceEntry(id: 'headscale', name: 'Headscale', category: 'IT & Infrastructure', upstreamUrl: 'https://github.com/juanfont/headscale', executionMode: 'remote_api', notes: 'Self-hosted Tailscale control server'),

  // Communication & Hardware Lab
  ServiceEntry(id: 'bitchat_ios', name: 'BitChat (Apple)', category: 'Comms & Hardware', upstreamUrl: 'https://github.com/permissionlesstech/bitchat', executionMode: 'local_native', notes: 'BLE mesh messaging (iOS/macOS)'),
  ServiceEntry(id: 'bitchat_android', name: 'BitChat (Android)', category: 'Comms & Hardware', upstreamUrl: 'https://github.com/permissionlesstech/bitchat-android', executionMode: 'local_native', notes: 'BLE mesh messaging (Android)'),
  ServiceEntry(id: 'dolphy', name: 'Dolphy App', category: 'Comms & Hardware', upstreamUrl: 'https://github.com/unvoiddd/Dolphy-App', executionMode: 'local_native', notes: 'Android hardware & wireless lab'),
  ServiceEntry(id: 'mattermost', name: 'Mattermost', category: 'Comms & Hardware', upstreamUrl: 'https://github.com/mattermost/mattermost', executionMode: 'remote_api', notes: 'Team messaging'),
  ServiceEntry(id: 'mattermost_mobile', name: 'Mattermost Mobile', category: 'Comms & Hardware', upstreamUrl: 'https://github.com/mattermost/mattermost-mobile', executionMode: 'hybrid', notes: 'Mobile team messaging client reference'),
  ServiceEntry(id: 'zulip', name: 'Zulip', category: 'Comms & Hardware', upstreamUrl: 'https://github.com/zulip/zulip', executionMode: 'remote_api', notes: 'Threaded chat'),
  ServiceEntry(id: 'zulip_mobile', name: 'Zulip Mobile', category: 'Comms & Hardware', upstreamUrl: 'https://github.com/zulip/zulip-mobile', executionMode: 'hybrid', notes: 'Mobile threaded chat reference'),
  ServiceEntry(id: 'synapse', name: 'Matrix Synapse', category: 'Comms & Hardware', upstreamUrl: 'https://github.com/element-hq/synapse', executionMode: 'remote_api', notes: 'Federated E2EE messaging'),
  ServiceEntry(id: 'element_android', name: 'Element Android', category: 'Comms & Hardware', upstreamUrl: 'https://github.com/element-hq/element-android', executionMode: 'hybrid', notes: 'Android Matrix E2EE client reference'),
  ServiceEntry(id: 'element_x_ios', name: 'Element X iOS', category: 'Comms & Hardware', upstreamUrl: 'https://github.com/element-hq/element-x-ios', executionMode: 'hybrid', notes: 'iOS Matrix E2EE client reference'),
  ServiceEntry(id: 'nextcloud_talk', name: 'Nextcloud Talk', category: 'Comms & Hardware', upstreamUrl: 'https://github.com/nextcloud/spreed', executionMode: 'remote_api', notes: 'Audio/video & chat'),
  ServiceEntry(id: 'rocketchat', name: 'Rocket.Chat', category: 'Comms & Hardware', upstreamUrl: 'https://github.com/RocketChat/Rocket.Chat', executionMode: 'remote_api', notes: 'Team communication'),

  // Knowledge, Docs, Diagrams & Privacy
  ServiceEntry(id: 'nomad', name: 'Project NOMAD', category: 'Knowledge & Docs', upstreamUrl: 'https://github.com/Crosstalk-Solutions/project-nomad', executionMode: 'hybrid', notes: 'Offline knowledge resources'),
  ServiceEntry(id: 'kiwix', name: 'Kiwix', category: 'Knowledge & Docs', upstreamUrl: 'https://github.com/kiwix/kiwix-tools', executionMode: 'hybrid', notes: 'Offline ZIM archive & Wikipedia reader'),
  ServiceEntry(id: 'kolibri', name: 'Kolibri', category: 'Knowledge & Docs', upstreamUrl: 'https://github.com/learningequality/kolibri', executionMode: 'hybrid', notes: 'Offline-first educational learning platform'),
  ServiceEntry(id: 'bookstack', name: 'BookStack', category: 'Knowledge & Docs', upstreamUrl: 'https://github.com/BookStackApp/BookStack', executionMode: 'remote_api', notes: 'Structured wiki'),
  ServiceEntry(id: 'wikijs', name: 'Wiki.js', category: 'Knowledge & Docs', upstreamUrl: 'https://github.com/requarks/wiki', executionMode: 'remote_api', notes: 'Markdown wiki'),
  ServiceEntry(id: 'docmost', name: 'Docmost', category: 'Knowledge & Docs', upstreamUrl: 'https://github.com/docmost/docmost', executionMode: 'remote_api', notes: 'Collaborative docs'),
  ServiceEntry(id: 'nextcloud', name: 'Nextcloud', category: 'Knowledge & Docs', upstreamUrl: 'https://github.com/nextcloud/server', executionMode: 'remote_api', notes: 'Files & WebDAV'),
  ServiceEntry(id: 'appflowy', name: 'AppFlowy', category: 'Knowledge & Docs', upstreamUrl: 'https://github.com/AppFlowy-IO/AppFlowy', executionMode: 'hybrid', notes: 'Local-first workspace'),
  ServiceEntry(id: 'affine', name: 'AFFiNE', category: 'Knowledge & Docs', upstreamUrl: 'https://github.com/toeverything/AFFiNE', executionMode: 'remote_api', notes: 'Docs & whiteboards'),
  ServiceEntry(id: 'drawio', name: 'draw.io Desktop', category: 'Knowledge & Docs', upstreamUrl: 'https://github.com/jgraph/drawio-desktop', executionMode: 'hybrid', notes: 'Diagram studio'),
  ServiceEntry(id: 'cryptomator', name: 'Cryptomator', category: 'Privacy & Crypto', upstreamUrl: 'https://github.com/cryptomator/cryptomator', executionMode: 'hybrid', notes: 'Client-side file encryption'),
  ServiceEntry(id: 'veracrypt', name: 'VeraCrypt', category: 'Privacy & Crypto', upstreamUrl: 'https://github.com/veracrypt/VeraCrypt', executionMode: 'remote_api', notes: 'Volume encryption (desktop)'),
  ServiceEntry(id: 'gnupg', name: 'GnuPG', category: 'Privacy & Crypto', upstreamUrl: 'https://github.com/GnuPG', executionMode: 'hybrid', notes: 'PGP signing & encryption'),
  ServiceEntry(id: 'age', name: 'age', category: 'Privacy & Crypto', upstreamUrl: 'https://github.com/FiloSottile/age', executionMode: 'hybrid', notes: 'Modern file encryption'),
  ServiceEntry(id: 'openssl', name: 'OpenSSL', category: 'Privacy & Crypto', upstreamUrl: 'https://github.com/openssl/openssl', executionMode: 'hybrid', notes: 'TLS/PKI inspection'),

  // Developer, Backend & AI
  ServiceEntry(id: 'it_tools', name: 'IT-Tools', category: 'Developer & AI', upstreamUrl: 'https://github.com/CorentinTh/it-tools.git', executionMode: 'local_native', notes: 'Built-in offline developer & IT utilities'),
  ServiceEntry(id: 'appwrite', name: 'Appwrite', category: 'Developer & AI', upstreamUrl: 'https://github.com/appwrite/appwrite.git', executionMode: 'remote_api', notes: 'Backend services'),
  ServiceEntry(id: 'ollama', name: 'Ollama', category: 'Developer & AI', upstreamUrl: 'https://github.com/ollama/ollama', executionMode: 'remote_api', notes: 'Local LLM inference server'),
  ServiceEntry(id: 'qdrant', name: 'Qdrant', category: 'Developer & AI', upstreamUrl: 'https://github.com/qdrant/qdrant', executionMode: 'remote_api', notes: 'Vector DB for RAG'),
];

Future<void> syncCatalogToDb() async {
  final db = await UnifiedDatabase.instance.database;
  final batch = db.batch();
  final now = DateTime.now().toIso8601String();
  for (final s in kServiceCatalog) {
    batch.insert(
      'services',
      {
        'id': s.id,
        'name': s.name,
        'category': s.category,
        'upstream_url': s.upstreamUrl,
        'execution_mode': s.executionMode,
        'status': s.executionMode == 'local_native' ? 'active_local' : 'configured',
        'notes': s.notes,
        'updated_at': now,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }
  await batch.commit(noResult: true);
}
