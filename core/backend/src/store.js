import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { REPO_ROOT, getCombinedCatalog } from './registry.js';

const DEFAULT_DATA_PATH = path.join(REPO_ROOT, 'deployment/data/unified-store.json');

function createInitialMemoryState() {
  return {
    users: [],
    assets: [
      {
        id: crypto.randomUUID(),
        asset_tag: 'CORE-SRV-01',
        name: 'Unified Platform Gateway',
        asset_type: 'server',
        status: 'active',
        metadata: { cpu: '8 vCPU', ram: '32 GB', os: 'Linux / Docker' },
        created_at: new Date().toISOString(),
        updated_at: new Date().toISOString(),
      },
      {
        id: crypto.randomUUID(),
        asset_tag: 'EDGE-RPI-01',
        name: 'Raspberry Pi Sensor Node',
        asset_type: 'endpoint',
        status: 'active',
        metadata: { role: 'Pi-hole + Suricata + BitChat Bridge' },
        created_at: new Date().toISOString(),
        updated_at: new Date().toISOString(),
      },
    ],
    racks: [
      {
        id: crypto.randomUUID(),
        name: 'Main Datacenter Rack A1',
        total_units: 42,
        power_budget_watts: 4500,
        units: [
          { unit_number: 42, label: 'Core Switch (48p)', status: 'active' },
          { unit_number: 40, label: 'Headscale / Pi-hole Appliance', status: 'active' },
          { unit_number: 38, label: 'Unified Core Server', status: 'active' },
          { unit_number: 34, label: 'Wazuh + Timesketch Node', status: 'active' },
        ],
      },
    ],
    networks: [
      {
        id: crypto.randomUUID(),
        name: 'Core Management VLAN',
        cidr: '10.10.0.0/24',
        vlan_id: 10,
        gateway: '10.10.0.1',
        description: 'Internal control plane & Docker bridge',
      },
      {
        id: crypto.randomUUID(),
        name: 'Security Monitoring VLAN',
        cidr: '10.20.0.0/24',
        vlan_id: 20,
        gateway: '10.20.0.1',
        description: 'Wazuh, Suricata, Zeek, and scan workers',
      },
    ],
    workItems: [
      {
        id: crypto.randomUUID(),
        item_type: 'task',
        title: 'Verify all 61 upstream repositories in Unified Registry',
        description: 'Confirm repository manifest, license inventory, and service adapters.',
        priority: 'high',
        status: 'in_progress',
        created_at: new Date().toISOString(),
        updated_at: new Date().toISOString(),
      },
      {
        id: crypto.randomUUID(),
        item_type: 'incident',
        title: 'Review Wazuh & Suricata baseline alert rules',
        description: 'Correlate network IDS rules with TheHive incident templates.',
        priority: 'medium',
        status: 'open',
        created_at: new Date().toISOString(),
        updated_at: new Date().toISOString(),
      },
      {
        id: crypto.randomUUID(),
        item_type: 'ticket',
        title: 'Provision Headscale mesh node for Raspberry Pi sensor',
        description: 'Enroll edge sensor into Core Management VLAN.',
        priority: 'medium',
        status: 'review',
        created_at: new Date().toISOString(),
        updated_at: new Date().toISOString(),
      },
    ],
    projects: [
      { id: crypto.randomUUID(), key: 'CORE', name: 'Unified Platform Core', description: 'All-in-One Cyber & IT ecosystem' },
      { id: crypto.randomUUID(), key: 'SOC', name: 'Security Operations', description: 'Wazuh, Suricata, TheHive, Timesketch, MobSF' },
    ],
    messages: [
      {
        id: crypto.randomUUID(),
        channel: '#general',
        transport: 'matrix_mattermost',
        sender: 'system',
        body: 'Unified Comms Hub online (Matrix Synapse, Mattermost, Zulip, Rocket.Chat & BitChat BLE Mesh).',
        created_at: new Date().toISOString(),
      },
      {
        id: crypto.randomUUID(),
        channel: '#bitchat-mesh',
        transport: 'ble_mesh',
        sender: 'edge-rpi-01',
        body: 'BLE Mesh beacon active — offline peer queue ready.',
        created_at: new Date().toISOString(),
      },
    ],
    diagrams: [
      {
        id: crypto.randomUUID(),
        title: 'Unified Platform Network & Service Topology',
        nodes: [
          { id: 'caddy', label: 'Caddy Gateway (:80/:443)', x: 60, y: 40 },
          { id: 'core', label: 'Core Backend (:3000)', x: 320, y: 40 },
          { id: 'pg', label: 'PostgreSQL + Redis', x: 580, y: 40 },
          { id: 'sec', label: 'Security Stack (Wazuh/Trivy/ZAP)', x: 180, y: 150 },
          { id: 'ai', label: 'AI Lab (Ollama + Qdrant)', x: 460, y: 150 },
        ],
        edges: [
          ['caddy', 'core'],
          ['core', 'pg'],
          ['core', 'sec'],
          ['core', 'ai'],
        ],
        updated_at: new Date().toISOString(),
      },
    ],
    scans: [],
    securityFindings: [
      {
        id: crypto.randomUUID(),
        source_engine: 'trivy',
        cve_id: 'CVE-2024-0000',
        severity: 'low',
        title: 'Baseline container image SBOM audit pending',
        description: 'Run Trivy against local images once Docker security profile is active.',
        status: 'open',
        detected_at: new Date().toISOString(),
      },
    ],
    knowledgeItems: [
      {
        id: crypto.randomUUID(),
        category: 'Architecture',
        title: 'Unified All-in-One System Runbook',
        content:
          'All 73 repositories in repositories/upstream/ are indexed by the Unified Registry and grouped into modular Docker profiles: core, security, it-ops, knowledge, vault, ai, identity, comms, and developer.',
        tags: ['runbook', 'architecture', 'unified'],
        safety_level: 'read-only',
        language: 'en',
        updated_at: new Date().toISOString(),
      },
      {
        id: crypto.randomUUID(),
        category: 'Linux',
        title: 'Linux Distro Package & Service Cheat Sheet (15 Distros)',
        content:
          '[read-only] systemctl status <svc> | journalctl -u <svc> -n 50. [state-changing] apt update && apt upgrade (Ubuntu/Debian/Kali/Mint/RPi OS) | dnf upgrade (Fedora/RHEL/Rocky/Alma) | pacman -Syu (Arch) | apk update && apk upgrade (Alpine) | zypper up (openSUSE) | nixos-rebuild switch (NixOS) | pveversion (Proxmox VE).',
        tags: ['linux', 'ubuntu', 'debian', 'kali', 'arch', 'fedora', 'rhel', 'alpine', 'proxmox', 'nixos'],
        safety_level: 'state-changing',
        language: 'en',
        updated_at: new Date().toISOString(),
      },
      {
        id: crypto.randomUUID(),
        category: 'Linux (AR)',
        title: 'مرجع أوامر لينكس وفحص الشبكة والنظام',
        content:
          '[read-only] فحص المنافذ والعمليات: ss -tulpn | df -h | free -m. [destructive] حذف مجلد نهائياً: rm -rf (يتطلب مراجعة المستخدم قبل التنفيذ).',
        tags: ['linux', 'arabic', 'security', 'networking'],
        safety_level: 'read-only',
        language: 'ar',
        updated_at: new Date().toISOString(),
      },
      {
        id: crypto.randomUUID(),
        category: 'Programming',
        title: 'Full-Stack & Systems Languages Reference',
        content:
          'Covers Python (FastAPI/Django), TypeScript/JavaScript (React/Next.js/Node.js), Dart (Flutter), Go, Rust, C/C++, Swift, Kotlin, Java, PHP (Laravel/Symfony), C#, SQL, Bash, PowerShell, Ruby, and R with PostgreSQL, Redis, Docker, and Kubernetes.',
        tags: ['python', 'typescript', 'dart', 'flutter', 'go', 'rust', 'swift', 'kotlin', 'sql'],
        safety_level: 'read-only',
        language: 'en',
        updated_at: new Date().toISOString(),
      },
    ],
    apiRequests: [
      {
        id: crypto.randomUUID(),
        collection_name: 'Unified Core',
        name: 'List All Repositories',
        method: 'GET',
        url: '/api/v1/repositories',
        headers: {},
        body: '',
        updated_at: new Date().toISOString(),
      },
    ],
    vaultItems: [],
    licenses: [
      { id: crypto.randomUUID(), name: 'Unified Platform Enterprise', seats: 50, used: 12, expires_at: '2027-12-31', vendor: 'Self-Hosted' },
    ],
    directory: [
      { id: crypto.randomUUID(), name: 'SOC Lead', department: 'Cybersecurity', role: 'sec_analyst', email: 'soc@unified.local', status: 'active' },
      { id: crypto.randomUUID(), name: 'Infra Architect', department: 'IT Operations', role: 'it_admin', email: 'infra@unified.local', status: 'active' },
    ],
    dnsBlocklist: [
      { id: crypto.randomUUID(), domain: 'telemetry.example.invalid', category: 'telemetry', enabled: true },
      { id: crypto.randomUUID(), domain: 'malware-c2.example.invalid', category: 'threat-intel', enabled: true },
    ],
    meshPeers: [
      { id: crypto.randomUUID(), hostname: 'unified-gateway', mesh_ip: '100.64.0.1', public_key: 'wg-gateway-placeholder', status: 'online' },
    ],
    auditLogs: [],
    notifications: [
      {
        id: crypto.randomUUID(),
        level: 'info',
        title: 'Unified Platform Ready',
        message: '73 upstream repositories indexed into Unified Registry.',
        read: false,
        created_at: new Date().toISOString(),
      },
    ],
    nfcProfiles: [
      {
        id: crypto.randomUUID(),
        name: 'Lab Asset Tag (NDEF URI)',
        recordType: 'uri',
        payload: 'https://unified.local/assets/SRV-01',
        capacityBytes: 144,
        verified: true,
        created_at: new Date().toISOString(),
      },
    ],
    adminSettings: {
      deploymentProfile: 'core',
      aiRoutingPolicy: 'local_first',
      defaultLocale: 'en',
      allowCloudAi: false,
      retentionDays: 90,
      updated_at: new Date().toISOString(),
    },
    syncOutbox: [],
    nextOutboxId: 1,
    nextAuditId: 1,
  };
}

class JsonStore {
  constructor(filePath = DEFAULT_DATA_PATH, { persist = true } = {}) {
    this.mode = 'standalone_json';
    this.filePath = filePath;
    this.persist = persist;
    this.state = this.#load();
  }

  #load() {
    if (this.persist && this.filePath && fs.existsSync(this.filePath)) {
      try {
        return JSON.parse(fs.readFileSync(this.filePath, 'utf8'));
      } catch {
        // fallback to fresh state if corrupted
      }
    }
    const fresh = createInitialMemoryState();
    this.#save(fresh);
    return fresh;
  }

  #save(state = this.state) {
    if (!this.persist || !this.filePath) return;
    fs.mkdirSync(path.dirname(this.filePath), { recursive: true });
    fs.writeFileSync(this.filePath, JSON.stringify(state, null, 2));
  }

  async healthCheck() {
    return { status: 'ok', database: 'standalone-json' };
  }

  async syncServicesCatalog() {
    return getCombinedCatalog().length;
  }

  async createUser({ username, email, displayName, passwordHash, role }) {
    if (this.state.users.some((u) => u.username === username || u.email === email)) {
      const err = new Error('Username or email already exists');
      err.code = '23505';
      throw err;
    }
    const assignedRole = role || (this.state.users.length === 0 ? 'super_admin' : 'viewer');
    const user = {
      id: crypto.randomUUID(),
      username,
      email,
      display_name: displayName || username,
      password_hash: passwordHash,
      roles: [assignedRole],
      is_active: true,
      created_at: new Date().toISOString(),
    };
    this.state.users.push(user);
    this.#save();
    return { id: user.id, username: user.username, email: user.email, display_name: user.display_name, roles: user.roles };
  }

  async findUserByUsername(username) {
    return this.state.users.find((u) => u.username === username && u.is_active) || null;
  }

  async audit(actorId, action, entityTable, entityId = null, details = {}) {
    this.state.auditLogs.unshift({
      id: this.state.nextAuditId++,
      actor_user_id: actorId,
      action,
      entity_table: entityTable,
      entity_id: entityId,
      details,
      created_at: new Date().toISOString(),
    });
    if (this.state.auditLogs.length > 500) this.state.auditLogs.length = 500;
    this.#save();
  }

  async listAuditLogs(limit = 50) {
    return this.state.auditLogs.slice(0, limit);
  }

  async listAssets() {
    return this.state.assets;
  }

  async createAsset({ assetTag, name, assetType, ownerUserId, metadata }) {
    if (this.state.assets.some((a) => a.asset_tag === assetTag)) {
      const err = new Error('Asset tag already exists');
      err.code = '23505';
      throw err;
    }
    const item = {
      id: crypto.randomUUID(),
      asset_tag: assetTag,
      name,
      asset_type: assetType,
      owner_user_id: ownerUserId,
      status: 'active',
      metadata: metadata || {},
      created_at: new Date().toISOString(),
      updated_at: new Date().toISOString(),
    };
    this.state.assets.unshift(item);
    this.#save();
    return item;
  }

  async listRacks() {
    return this.state.racks;
  }

  async listNetworks() {
    return this.state.networks;
  }

  async createNetwork({ name, cidr, vlanId, gateway, description }) {
    const item = {
      id: crypto.randomUUID(),
      name,
      cidr,
      vlan_id: vlanId ? Number(vlanId) : null,
      gateway: gateway || null,
      description: description || '',
    };
    this.state.networks.push(item);
    this.#save();
    return item;
  }

  async mountRackUnit(rackId, { unitNumber, label, status = 'active' }) {
    const rack = this.state.racks.find((r) => r.id === rackId) || this.state.racks[0];
    if (!rack) return null;
    rack.units = rack.units || [];
    const existingIdx = rack.units.findIndex((u) => u.unit_number === Number(unitNumber));
    const entry = { unit_number: Number(unitNumber), label, status };
    if (existingIdx >= 0) rack.units[existingIdx] = entry;
    else rack.units.push(entry);
    rack.units.sort((a, b) => b.unit_number - a.unit_number);
    this.#save();
    return rack;
  }

  async listProjects() {
    return this.state.projects || [];
  }

  async createProject({ key, name, description }) {
    const item = { id: crypto.randomUUID(), key: String(key).toUpperCase(), name, description: description || '' };
    this.state.projects = this.state.projects || [];
    this.state.projects.push(item);
    this.#save();
    return item;
  }

  async listWorkItems() {
    return this.state.workItems;
  }

  async createWorkItem({ itemType, title, description, priority, reporterId, relatedAssetId = null, projectId = null, relatedFindingId = null }) {
    const item = {
      id: crypto.randomUUID(),
      item_type: itemType,
      title,
      description: description || '',
      priority: priority || 'medium',
      status: 'open',
      reporter_id: reporterId,
      related_asset_id: relatedAssetId,
      project_id: projectId,
      related_finding_id: relatedFindingId,
      created_at: new Date().toISOString(),
      updated_at: new Date().toISOString(),
    };
    this.state.workItems.unshift(item);
    this.#save();
    return item;
  }

  async updateWorkItemStatus(id, status) {
    const item = this.state.workItems.find((w) => w.id === id);
    if (!item) return null;
    item.status = status;
    item.updated_at = new Date().toISOString();
    this.#save();
    return item;
  }

  async listMessages(channel) {
    const list = this.state.messages || [];
    return channel ? list.filter((m) => m.channel === channel) : list;
  }

  async createMessage({ channel = '#general', transport = 'unified_chat', sender, body }) {
    const item = {
      id: crypto.randomUUID(),
      channel,
      transport,
      sender,
      body,
      created_at: new Date().toISOString(),
    };
    this.state.messages = this.state.messages || [];
    this.state.messages.push(item);
    this.#save();
    return item;
  }

  async listDiagrams() {
    return this.state.diagrams || [];
  }

  async createDiagram({ title, nodes = [], edges = [] }) {
    const item = { id: crypto.randomUUID(), title, nodes, edges, updated_at: new Date().toISOString() };
    this.state.diagrams = this.state.diagrams || [];
    this.state.diagrams.unshift(item);
    this.#save();
    return item;
  }

  async listScans() {
    return this.state.scans;
  }

  async createScan({ engine, target, authorizedBy, status, summary, assetId = null }) {
    const item = {
      id: crypto.randomUUID(),
      engine,
      target,
      asset_id: assetId,
      authorized_by: authorizedBy,
      status,
      started_at: new Date().toISOString(),
      finished_at: status === 'completed' ? new Date().toISOString() : null,
      summary: summary || {},
    };
    this.state.scans.unshift(item);
    this.#save();
    return item;
  }

  async listSecurityFindings() {
    return this.state.securityFindings;
  }

  async createSecurityFinding({ sourceEngine, severity, title, description, cveId, assetId = null, scanId = null }) {
    const item = {
      id: crypto.randomUUID(),
      source_engine: sourceEngine,
      severity,
      title,
      description: description || '',
      cve_id: cveId || null,
      asset_id: assetId,
      scan_id: scanId,
      status: 'open',
      detected_at: new Date().toISOString(),
    };
    this.state.securityFindings.unshift(item);
    if (severity === 'critical' || severity === 'high') {
      await this.createNotification({
        level: 'warning',
        title: `${severity.toUpperCase()} Finding (${sourceEngine})`,
        message: title,
      });
    }
    this.#save();
    return item;
  }

  async escalateFinding(findingId, actorId) {
    const finding = this.state.securityFindings.find((f) => f.id === findingId);
    if (!finding) return null;
    finding.status = 'escalated';
    const incident = await this.createWorkItem({
      itemType: 'incident',
      title: `[TheHive/SOC] ${finding.title}`,
      description: `Escalated from ${finding.source_engine} finding (${finding.severity}): ${finding.description || ''}`,
      priority: finding.severity === 'critical' || finding.severity === 'high' ? 'high' : 'medium',
      reporterId: actorId,
      relatedAssetId: finding.asset_id || null,
      relatedFindingId: finding.id,
    });
    await this.createNotification({
      level: 'info',
      title: 'Finding Escalated to Incident',
      message: `${finding.title} -> Incident ${incident.id.slice(0, 8)}`,
    });
    this.#save();
    return { finding, incident };
  }

  async listNotifications() {
    return this.state.notifications || [];
  }

  async createNotification({ level = 'info', title, message }) {
    const n = { id: crypto.randomUUID(), level, title, message, read: false, created_at: new Date().toISOString() };
    this.state.notifications = this.state.notifications || [];
    this.state.notifications.unshift(n);
    if (this.state.notifications.length > 50) this.state.notifications.length = 50;
    this.#save();
    return n;
  }

  async markNotificationRead(id) {
    const n = (this.state.notifications || []).find((x) => x.id === id);
    if (!n) return null;
    n.read = true;
    this.#save();
    return n;
  }

  async globalSearch(query) {
    const q = String(query || '').trim().toLowerCase();
    if (!q) return { repositories: [], assets: [], workItems: [], findings: [], knowledge: [] };
    const repos = getCombinedCatalog()
      .filter((r) => `${r.id} ${r.name} ${r.category} ${r.description}`.toLowerCase().includes(q))
      .slice(0, 15);
    const assets = this.state.assets.filter((a) => `${a.asset_tag} ${a.name} ${a.asset_type}`.toLowerCase().includes(q));
    const workItems = this.state.workItems.filter((w) => `${w.title} ${w.description} ${w.item_type}`.toLowerCase().includes(q));
    const findings = this.state.securityFindings.filter((f) => `${f.title} ${f.source_engine} ${f.cve_id || ''}`.toLowerCase().includes(q));
    const knowledge = this.state.knowledgeItems.filter((k) => `${k.title} ${k.category} ${k.content}`.toLowerCase().includes(q));
    return { repositories: repos, assets, workItems, findings, knowledge };
  }

  async listKnowledgeItems() {
    return this.state.knowledgeItems;
  }

  async createKnowledgeItem({ category, title, content, tags, authorId }) {
    const item = {
      id: crypto.randomUUID(),
      category: category || 'General',
      title,
      content,
      tags: Array.isArray(tags) ? tags : [],
      author_id: authorId,
      updated_at: new Date().toISOString(),
    };
    this.state.knowledgeItems.unshift(item);
    this.#save();
    return item;
  }

  async listApiRequests() {
    return this.state.apiRequests;
  }

  async createApiRequest({ ownerId, collectionName, name, method, url, headers, body }) {
    const item = {
      id: crypto.randomUUID(),
      owner_id: ownerId,
      collection_name: collectionName || 'Default',
      name,
      method: (method || 'GET').toUpperCase(),
      url,
      headers: headers || {},
      body: body || '',
      updated_at: new Date().toISOString(),
    };
    this.state.apiRequests.unshift(item);
    this.#save();
    return item;
  }

  async listVaultItems(ownerId) {
    return (this.state.vaultItems || []).filter((v) => v.owner_id === ownerId);
  }

  async createVaultItem({ ownerId, title, username, encryptedSecret, url, notes }) {
    const item = {
      id: crypto.randomUUID(),
      owner_id: ownerId,
      title,
      username: username || '',
      encrypted_secret: encryptedSecret,
      url: url || '',
      notes: notes || '',
      created_at: new Date().toISOString(),
    };
    this.state.vaultItems = this.state.vaultItems || [];
    this.state.vaultItems.unshift(item);
    this.#save();
    return item;
  }

  async listLicenses() {
    return this.state.licenses || [];
  }

  async createLicense({ name, seats, used = 0, expiresAt, vendor }) {
    const item = { id: crypto.randomUUID(), name, seats: Number(seats || 1), used: Number(used || 0), expires_at: expiresAt || '', vendor: vendor || '' };
    this.state.licenses = this.state.licenses || [];
    this.state.licenses.unshift(item);
    this.#save();
    return item;
  }

  async listDirectory() {
    return this.state.directory || [];
  }

  async createDirectoryEntry({ name, department, role, email }) {
    const item = { id: crypto.randomUUID(), name, department: department || 'General', role: role || 'viewer', email: email || '', status: 'active' };
    this.state.directory = this.state.directory || [];
    this.state.directory.unshift(item);
    this.#save();
    return item;
  }

  async listDnsBlocklist() {
    return this.state.dnsBlocklist || [];
  }

  async addDnsBlockRule({ domain, category = 'custom' }) {
    const item = { id: crypto.randomUUID(), domain: String(domain).toLowerCase(), category, enabled: true };
    this.state.dnsBlocklist = this.state.dnsBlocklist || [];
    this.state.dnsBlocklist.unshift(item);
    this.#save();
    return item;
  }

  async listMeshPeers() {
    return this.state.meshPeers || [];
  }

  async addMeshPeer({ hostname, publicKey }) {
    const peers = this.state.meshPeers || [];
    const nextOctet = peers.length + 2;
    const item = {
      id: crypto.randomUUID(),
      hostname,
      mesh_ip: `100.64.0.${nextOctet}`,
      public_key: publicKey,
      status: 'provisioned',
    };
    peers.push(item);
    this.state.meshPeers = peers;
    this.#save();
    return item;
  }

  async pushSyncMutations(deviceId, mutations) {
    for (const m of mutations) {
      const p = m.payload || {};
      const syncTag = `${deviceId}:${m.entityTable}:${m.entityId}`;
      if (m.operation === 'insert' || m.operation === 'update') {
        if (m.entityTable === 'it_assets' && !this.state.assets.some((a) => a.sync_ref === syncTag)) {
          this.state.assets.unshift({
            id: crypto.randomUUID(),
            sync_ref: syncTag,
            asset_tag: p.asset_tag || `MOB-${m.entityId}`,
            name: p.name || 'Mobile Asset',
            asset_type: p.asset_type || 'endpoint',
            ip_address: p.ip_address || null,
            location: p.location || null,
            status: p.status || 'active',
            updated_at: p.updated_at || new Date().toISOString(),
          });
        } else if (m.entityTable === 'work_items' && !this.state.workItems.some((w) => w.sync_ref === syncTag)) {
          this.state.workItems.unshift({
            id: crypto.randomUUID(),
            sync_ref: syncTag,
            item_type: p.item_type || 'ticket',
            title: p.title || 'Mobile Work Item',
            description: p.description || '',
            priority: p.priority || 'medium',
            status: p.status || 'open',
            assignee: p.assignee || null,
            created_at: p.created_at || new Date().toISOString(),
          });
        } else if (m.entityTable === 'security_findings' && !this.state.securityFindings.some((f) => f.sync_ref === syncTag)) {
          this.state.securityFindings.unshift({
            id: crypto.randomUUID(),
            sync_ref: syncTag,
            source_engine: p.source || 'mobile',
            severity: p.severity || 'medium',
            title: p.title || 'Mobile Finding',
            target: p.target || '',
            description: p.description || '',
            status: p.status || 'open',
            detected_at: p.detected_at || new Date().toISOString(),
          });
        } else if (m.entityTable === 'knowledge_items' && !this.state.knowledgeItems.some((k) => k.sync_ref === syncTag)) {
          this.state.knowledgeItems.unshift({
            id: crypto.randomUUID(),
            sync_ref: syncTag,
            category: p.category || 'General',
            title: p.title || 'Mobile Note',
            content: p.content || '',
            tags: typeof p.tags === 'string' ? p.tags.split(',').map((s) => s.trim()).filter(Boolean) : (p.tags || []),
            updated_at: p.updated_at || new Date().toISOString(),
          });
        } else if (m.entityTable === 'api_requests' && !this.state.apiRequests.some((r) => r.sync_ref === syncTag)) {
          this.state.apiRequests.unshift({
            id: crypto.randomUUID(),
            sync_ref: syncTag,
            collection_name: p.collection_name || 'Mobile Sync',
            name: p.name || `${p.method || 'GET'} ${p.url || ''}`,
            method: p.method || 'GET',
            url: p.url || '',
            headers: {},
            body: p.body || '',
            updated_at: p.updated_at || new Date().toISOString(),
          });
        } else if (m.entityTable === 'hardware_records' && (p.module === 'comms' || p.module === 'bitchat')) {
          this.state.commsMessages = this.state.commsMessages || [];
          if (!this.state.commsMessages.some((c) => c.sync_ref === syncTag)) {
            this.state.commsMessages.push({
              id: crypto.randomUUID(),
              sync_ref: syncTag,
              channel: p.module === 'bitchat' ? '#bitchat-mesh' : '#general',
              sender: deviceId,
              body: p.payload || p.title || '',
              created_at: p.created_at || new Date().toISOString(),
            });
          }
        }
      }
      this.state.syncOutbox.push({
        id: this.state.nextOutboxId++,
        device_id: deviceId,
        entity_table: m.entityTable,
        entity_id: String(m.entityId),
        operation: m.operation,
        payload: p,
        synced: true,
        created_at: new Date().toISOString(),
      });
    }
    this.#save();
    return mutations.length;
  }

  async getSyncSnapshot() {
    return {
      assets: this.state.assets,
      workItems: this.state.workItems,
      findings: this.state.securityFindings,
      knowledge: this.state.knowledgeItems,
      apiRequests: this.state.apiRequests,
      racks: this.state.racks,
      messages: this.state.commsMessages || [],
      serverTime: new Date().toISOString(),
    };
  }

  async pullSyncMutations(sinceId = 0) {
    return this.state.syncOutbox.filter((row) => row.id > sinceId).slice(0, 200);
  }

  async listNfcProfiles() {
    return this.state.nfcProfiles || [];
  }

  async createNfcProfile({ name, recordType, payload, capacityBytes = 144, verified = false }) {
    this.state.nfcProfiles = this.state.nfcProfiles || [];
    const item = {
      id: crypto.randomUUID(),
      name,
      recordType: recordType || 'text',
      payload,
      capacityBytes,
      verified: Boolean(verified),
      created_at: new Date().toISOString(),
    };
    this.state.nfcProfiles.unshift(item);
    this.#save();
    return item;
  }

  async getAdminSettings() {
    return this.state.adminSettings || {
      deploymentProfile: 'core',
      aiRoutingPolicy: 'local_first',
      defaultLocale: 'en',
      allowCloudAi: false,
      retentionDays: 90,
    };
  }

  async updateAdminSettings(patch = {}) {
    const current = await this.getAdminSettings();
    this.state.adminSettings = {
      ...current,
      ...patch,
      updated_at: new Date().toISOString(),
    };
    this.#save();
    return this.state.adminSettings;
  }

  async getSummary() {
    return {
      assetsCount: this.state.assets.length,
      racksCount: this.state.racks.length,
      networksCount: this.state.networks.length,
      workItemsCount: this.state.workItems.length,
      scansCount: this.state.scans.length,
      findingsCount: this.state.securityFindings.length,
      knowledgeCount: this.state.knowledgeItems.length,
      apiRequestsCount: this.state.apiRequests.length,
      storeMode: this.mode,
    };
  }
}

class PostgresStore {
  constructor(pool) {
    this.mode = 'postgresql';
    this.pool = pool;
    this._nfcProfiles = [];
    this._adminSettings = {
      deploymentProfile: 'core',
      aiRoutingPolicy: 'local_first',
      defaultLocale: 'en',
      allowCloudAi: false,
      retentionDays: 90,
      updated_at: new Date().toISOString(),
    };
  }

  async healthCheck() {
    await this.pool.query('SELECT 1');
    return { status: 'ok', database: 'connected' };
  }

  async syncServicesCatalog() {
    const items = getCombinedCatalog();
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      for (const s of items) {
        await client.query(
          `INSERT INTO services (id, name, category, upstream_url, upstream_commit, endpoint_url, integration_mode, status)
           VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
           ON CONFLICT (id) DO UPDATE SET
             name = EXCLUDED.name,
             category = EXCLUDED.category,
             upstream_url = EXCLUDED.upstream_url,
             upstream_commit = EXCLUDED.upstream_commit,
             endpoint_url = EXCLUDED.endpoint_url,
             integration_mode = EXCLUDED.integration_mode,
             status = EXCLUDED.status,
             updated_at = NOW()`,
          [s.id, s.name, s.category, s.upstreamUrl || 'local', s.commit || null, s.endpointUrl, s.integrationMode, s.status],
        );
      }
      await client.query('COMMIT');
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
    return items.length;
  }

  async createUser({ username, email, displayName, passwordHash, role = 'viewer' }) {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const result = await client.query(
        `INSERT INTO users (username, email, display_name, password_hash)
         VALUES ($1, $2, $3, $4)
         RETURNING id, username, email, display_name`,
        [username, email, displayName || username, passwordHash],
      );
      const user = result.rows[0];
      await client.query(
        `INSERT INTO user_roles (user_id, role_id)
         SELECT $1, id FROM roles WHERE name = $2
         ON CONFLICT DO NOTHING`,
        [user.id, role],
      );
      await client.query('COMMIT');
      return { ...user, roles: [role] };
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }

  async findUserByUsername(username) {
    const result = await this.pool.query(
      `SELECT u.id, u.username, u.email, u.password_hash,
              COALESCE(array_agg(r.name) FILTER (WHERE r.name IS NOT NULL), '{}') AS roles
       FROM users u
       LEFT JOIN user_roles ur ON ur.user_id = u.id
       LEFT JOIN roles r ON r.id = ur.role_id
       WHERE u.username = $1 AND u.is_active = TRUE
       GROUP BY u.id`,
      [username],
    );
    return result.rows[0] || null;
  }

  async audit(actorId, action, entityTable, entityId = null, details = {}) {
    await this.pool.query(
      'INSERT INTO audit_logs (actor_user_id, action, entity_table, entity_id, details) VALUES ($1, $2, $3, $4, $5)',
      [actorId, action, entityTable, entityId, JSON.stringify(details)],
    );
  }

  async listAuditLogs(limit = 50) {
    const { rows } = await this.pool.query('SELECT * FROM audit_logs ORDER BY created_at DESC LIMIT $1', [limit]);
    return rows;
  }

  async listAssets() {
    const { rows } = await this.pool.query('SELECT * FROM assets ORDER BY updated_at DESC');
    return rows;
  }

  async createAsset({ assetTag, name, assetType, ownerUserId, metadata }) {
    const { rows } = await this.pool.query(
      `INSERT INTO assets (asset_tag, name, asset_type, owner_user_id, metadata)
       VALUES ($1, $2, $3, $4, $5) RETURNING *`,
      [assetTag, name, assetType, ownerUserId, JSON.stringify(metadata || {})],
    );
    return rows[0];
  }

  async listRacks() {
    const { rows } = await this.pool.query('SELECT * FROM racks ORDER BY id');
    return rows;
  }

  async listNetworks() {
    const { rows } = await this.pool.query('SELECT * FROM networks ORDER BY name');
    return rows;
  }

  async createNetwork({ name, cidr, vlanId, gateway, description }) {
    const { rows } = await this.pool.query(
      `INSERT INTO networks (name, cidr, vlan_id, gateway, description)
       VALUES ($1, $2::cidr, $3, $4::inet, $5) RETURNING *`,
      [name, cidr, vlanId ? Number(vlanId) : null, gateway || null, description || ''],
    );
    return rows[0];
  }

  async mountRackUnit() {
    return null;
  }

  async listProjects() {
    const { rows } = await this.pool.query('SELECT * FROM projects ORDER BY created_at DESC');
    return rows;
  }

  async createProject({ key, name, description }) {
    const { rows } = await this.pool.query(
      'INSERT INTO projects (key, name, description) VALUES ($1, $2, $3) RETURNING *',
      [String(key).toUpperCase(), name, description || ''],
    );
    return rows[0];
  }

  async listWorkItems() {
    const { rows } = await this.pool.query('SELECT * FROM work_items ORDER BY updated_at DESC');
    return rows;
  }

  async createWorkItem({ itemType, title, description, priority, reporterId, relatedAssetId = null, projectId = null }) {
    const { rows } = await this.pool.query(
      `INSERT INTO work_items (item_type, title, description, priority, reporter_id, related_asset_id, project_id)
       VALUES ($1, $2, $3, $4, $5, $6, $7) RETURNING *`,
      [itemType, title, description || '', priority || 'medium', reporterId, relatedAssetId, projectId],
    );
    return rows[0];
  }

  async updateWorkItemStatus(id, status) {
    const { rows } = await this.pool.query(
      'UPDATE work_items SET status = $2, updated_at = NOW() WHERE id = $1 RETURNING *',
      [id, status],
    );
    return rows[0] || null;
  }

  async listMessages() {
    return [];
  }

  async createMessage({ channel, transport, sender, body }) {
    return { id: crypto.randomUUID(), channel, transport, sender, body, created_at: new Date().toISOString() };
  }

  async listDiagrams() {
    return [];
  }

  async createDiagram({ title, nodes = [], edges = [] }) {
    return { id: crypto.randomUUID(), title, nodes, edges, updated_at: new Date().toISOString() };
  }

  async listScans() {
    const { rows } = await this.pool.query('SELECT * FROM scans ORDER BY started_at DESC NULLS LAST');
    return rows;
  }

  async createScan({ engine, target, authorizedBy, status, summary }) {
    const { rows } = await this.pool.query(
      `INSERT INTO scans (engine, target, authorized_by, status, started_at, finished_at, summary)
       VALUES ($1, $2, $3, $4, NOW(), CASE WHEN $4 = 'completed' THEN NOW() ELSE NULL END, $5)
       RETURNING *`,
      [engine, target, authorizedBy, status, JSON.stringify(summary || {})],
    );
    return rows[0];
  }

  async listSecurityFindings() {
    const { rows } = await this.pool.query('SELECT * FROM security_findings ORDER BY detected_at DESC');
    return rows;
  }

  async createSecurityFinding({ sourceEngine, severity, title, description, cveId, assetId = null, scanId = null }) {
    const { rows } = await this.pool.query(
      `INSERT INTO security_findings (source_engine, severity, title, description, cve_id, asset_id, scan_id)
       VALUES ($1, $2, $3, $4, $5, $6, $7) RETURNING *`,
      [sourceEngine, severity, title, description || '', cveId || null, assetId, scanId],
    );
    return rows[0];
  }

  async escalateFinding(findingId, actorId) {
    const { rows } = await this.pool.query(
      `UPDATE security_findings SET status = 'escalated' WHERE id = $1 RETURNING *`,
      [findingId],
    );
    const finding = rows[0];
    if (!finding) return null;
    const incident = await this.createWorkItem({
      itemType: 'incident',
      title: `[TheHive/SOC] ${finding.title}`,
      description: `Escalated from ${finding.source_engine} (${finding.severity}): ${finding.description || ''}`,
      priority: finding.severity === 'critical' || finding.severity === 'high' ? 'high' : 'medium',
      reporterId: actorId,
      relatedAssetId: finding.asset_id || null,
    });
    return { finding, incident };
  }

  async listNotifications() {
    return [];
  }

  async markNotificationRead() {
    return null;
  }

  async globalSearch(query) {
    const q = `%${String(query || '').trim()}%`;
    const [assets, workItems, findings, knowledge] = await Promise.all([
      this.pool.query('SELECT * FROM assets WHERE name ILIKE $1 OR asset_tag ILIKE $1 LIMIT 15', [q]),
      this.pool.query('SELECT * FROM work_items WHERE title ILIKE $1 OR description ILIKE $1 LIMIT 15', [q]),
      this.pool.query('SELECT * FROM security_findings WHERE title ILIKE $1 OR source_engine ILIKE $1 LIMIT 15', [q]),
      this.pool.query('SELECT * FROM knowledge_items WHERE title ILIKE $1 OR content ILIKE $1 LIMIT 15', [q]),
    ]);
    const qLower = String(query || '').trim().toLowerCase();
    const repositories = getCombinedCatalog()
      .filter((r) => `${r.id} ${r.name} ${r.category} ${r.description}`.toLowerCase().includes(qLower))
      .slice(0, 15);
    return { repositories, assets: assets.rows, workItems: workItems.rows, findings: findings.rows, knowledge: knowledge.rows };
  }

  async listKnowledgeItems() {
    const { rows } = await this.pool.query('SELECT * FROM knowledge_items ORDER BY updated_at DESC');
    return rows;
  }

  async createKnowledgeItem({ category, title, content, tags, authorId }) {
    const { rows } = await this.pool.query(
      `INSERT INTO knowledge_items (category, title, content, tags, author_id)
       VALUES ($1, $2, $3, $4, $5) RETURNING *`,
      [category || 'General', title, content, Array.isArray(tags) ? tags : [], authorId],
    );
    return rows[0];
  }

  async listApiRequests() {
    const { rows } = await this.pool.query('SELECT * FROM api_requests ORDER BY updated_at DESC');
    return rows;
  }

  async createApiRequest({ ownerId, collectionName, name, method, url, headers, body }) {
    const { rows } = await this.pool.query(
      `INSERT INTO api_requests (owner_id, collection_name, name, method, url, headers, body)
       VALUES ($1, $2, $3, $4, $5, $6, $7) RETURNING *`,
      [ownerId, collectionName || 'Default', name, (method || 'GET').toUpperCase(), url, JSON.stringify(headers || {}), body || ''],
    );
    return rows[0];
  }

  async listVaultItems() { return []; }
  async createVaultItem({ ownerId, title, username, encryptedSecret, url, notes }) {
    return { id: crypto.randomUUID(), owner_id: ownerId, title, username, encrypted_secret: encryptedSecret, url, notes, created_at: new Date().toISOString() };
  }
  async listLicenses() { return []; }
  async createLicense({ name, seats, used = 0, expiresAt, vendor }) {
    return { id: crypto.randomUUID(), name, seats: Number(seats || 1), used: Number(used || 0), expires_at: expiresAt || '', vendor: vendor || '' };
  }
  async listDirectory() { return []; }
  async createDirectoryEntry({ name, department, role, email }) {
    return { id: crypto.randomUUID(), name, department: department || 'General', role: role || 'viewer', email: email || '', status: 'active' };
  }
  async listDnsBlocklist() { return []; }
  async addDnsBlockRule({ domain, category = 'custom' }) {
    return { id: crypto.randomUUID(), domain: String(domain).toLowerCase(), category, enabled: true };
  }
  async listMeshPeers() { return []; }
  async addMeshPeer({ hostname, publicKey }) {
    return { id: crypto.randomUUID(), hostname, mesh_ip: '100.64.0.2', public_key: publicKey, status: 'provisioned' };
  }

  async pushSyncMutations(deviceId, mutations) {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      for (const m of mutations) {
        await client.query(
          `INSERT INTO sync_outbox (device_id, entity_table, entity_id, operation, payload, synced)
           VALUES ($1, $2, $3, $4, $5, TRUE)`,
          [deviceId, m.entityTable, String(m.entityId), m.operation, JSON.stringify(m.payload || {})],
        );
      }
      await client.query('COMMIT');
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
    return mutations.length;
  }

  async pullSyncMutations(sinceId = 0) {
    const { rows } = await this.pool.query(
      'SELECT id, device_id, entity_table, entity_id, operation, payload, created_at FROM sync_outbox WHERE id > $1 ORDER BY id ASC LIMIT 200',
      [sinceId],
    );
    return rows;
  }

  async getSyncSnapshot() {
    const [assets, workItems, findings, knowledge, apiRequests, racks] = await Promise.all([
      this.listAssets(),
      this.listWorkItems(),
      this.listSecurityFindings(),
      this.listKnowledgeItems(),
      this.listApiRequests(),
      this.listRacks(),
    ]);
    return {
      assets,
      workItems,
      findings,
      knowledge,
      apiRequests,
      racks,
      messages: [],
      serverTime: new Date().toISOString(),
    };
  }

  async listNfcProfiles() {
    return this._nfcProfiles;
  }

  async createNfcProfile({ name, recordType, payload, capacityBytes = 144, verified = false }) {
    const item = {
      id: crypto.randomUUID(),
      name,
      recordType: recordType || 'text',
      payload,
      capacityBytes,
      verified: Boolean(verified),
      created_at: new Date().toISOString(),
    };
    this._nfcProfiles.unshift(item);
    return item;
  }

  async getAdminSettings() {
    return this._adminSettings;
  }

  async updateAdminSettings(patch = {}) {
    this._adminSettings = {
      ...this._adminSettings,
      ...patch,
      updated_at: new Date().toISOString(),
    };
    return this._adminSettings;
  }

  async getSummary() {
    const [assets, racks, networks, workItems, scans, findings, knowledge, apiReqs] = await Promise.all([
      this.pool.query('SELECT COUNT(*)::int AS c FROM assets'),
      this.pool.query('SELECT COUNT(*)::int AS c FROM racks'),
      this.pool.query('SELECT COUNT(*)::int AS c FROM networks'),
      this.pool.query('SELECT COUNT(*)::int AS c FROM work_items'),
      this.pool.query('SELECT COUNT(*)::int AS c FROM scans'),
      this.pool.query('SELECT COUNT(*)::int AS c FROM security_findings'),
      this.pool.query('SELECT COUNT(*)::int AS c FROM knowledge_items'),
      this.pool.query('SELECT COUNT(*)::int AS c FROM api_requests'),
    ]);
    return {
      assetsCount: assets.rows[0].c,
      racksCount: racks.rows[0].c,
      networksCount: networks.rows[0].c,
      workItemsCount: workItems.rows[0].c,
      scansCount: scans.rows[0].c,
      findingsCount: findings.rows[0].c,
      knowledgeCount: knowledge.rows[0].c,
      apiRequestsCount: apiReqs.rows[0].c,
      storeMode: this.mode,
    };
  }
}

export async function createStore({ standalone, persist = true, dataPath = DEFAULT_DATA_PATH } = {}) {
  const forceStandalone = standalone ?? process.env.UNIFIED_STANDALONE === 'true';
  if (forceStandalone) {
    return new JsonStore(dataPath, { persist });
  }
  try {
    const { createPool } = await import('./db.js');
    const pool = createPool();
    await pool.query('SELECT 1');
    const pgStore = new PostgresStore(pool);
    await pgStore.syncServicesCatalog().catch(() => {});
    return pgStore;
  } catch (err) {
    console.warn(`[WARN] PostgreSQL unavailable (${err.message}); falling back to standalone JSON store.`);
    return new JsonStore(dataPath, { persist });
  }
}
