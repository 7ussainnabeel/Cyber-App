const state = {
  view: 'overview',
  token: localStorage.getItem('up_token') || '',
  user: JSON.parse(localStorage.getItem('up_user') || 'null'),
  repos: [],
  summary: {},
  repoFilter: { q: '', category: '', profile: '' },
  chatChannel: '#general',
};

const VIEW_META = {
  overview: ['Command Overview', 'All-in-One Control Plane across 61+ unified repositories'],
  repositories: ['Unified Repositories Hub', 'Search, inspect, and probe every repository in repositories/upstream/'],
  security: ['Cybersecurity, DFIR & Scans', 'Wazuh, Suricata, Zeek, Nmap, Trivy, Nuclei, Gitleaks, ZAP, MobSF, TheHive & Timesketch'],
  projects: ['Projects & Kanban Board', 'OpenProject, Plane, Vikunja, Taiga, Leantime, Kanboard, WeKan, Redmine & Worklenz'],
  operations: ['IT Assets, Rackline & DNS', 'Snipe-IT, GLPI, Zammad, Rackline 42U Elevation, Pi-hole DNS & Headscale'],
  comms: ['Comms & Hardware Lab', 'Matrix Synapse, Mattermost, Zulip, Rocket.Chat, BitChat BLE Mesh & Dolphy NFC Lab'],
  vault: ['Vault, 2FAuth & Crypto Lab', 'Vaultwarden, Passbolt, KeePassXC, 2FAuth TOTP, OpenSSL TLS/Keygen & age Encryption'],
  knowledge: ['Knowledge & Architecture Diagrams', 'BookStack, Wiki.js, Docmost, AFFiNE, AppFlowy, Project NOMAD & draw.io Studio'],
  devtools: ['IT-Tools & API Studio', 'Offline Developer Utilities (CIDR, Regex, JWT, Hash, Base64) & Appwrite API Runner'],
  ai: ['AI Lab (Ollama + Qdrant RAG)', 'Local LLM inference enriched with Unified Knowledge & Security context'],
};

const CATEGORY_TO_VIEW = {
  'Cybersecurity': 'security',
  'Identity & Vault': 'vault',
  'Privacy & Crypto': 'vault',
  'Project & IT Mgmt': 'projects',
  'IT & Infrastructure': 'operations',
  'Comms & Hardware': 'comms',
  'Knowledge & Docs': 'knowledge',
};

function getTargetViewForRepo(r) {
  if (r.id === 'ollama' || r.id === 'qdrant') return 'ai';
  if (r.id === 'it-tools' || r.id === 'appwrite') return 'devtools';
  return CATEGORY_TO_VIEW[r.category] || 'overview';
}

function esc(str) {
  return String(str ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
}

async function api(path, opts = {}) {
  const headers = { 'Content-Type': 'application/json', ...(opts.headers || {}) };
  if (state.token) headers.Authorization = `Bearer ${state.token}`;
  const res = await fetch(path, { ...opts, headers });
  const data = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(data.error || `HTTP ${res.status}`);
  return data;
}

function updateAuthUI() {
  const el = document.getElementById('auth-status');
  const btn = document.getElementById('btn-open-auth');
  if (state.user && state.token) {
    el.textContent = `Signed in: ${state.user.username} (${(state.user.roles || ['viewer'])[0]})`;
    btn.textContent = 'Switch / Sign Out';
  } else {
    el.textContent = 'Not signed in (read-only catalog)';
    btn.textContent = 'Sign In / Register';
  }
}

async function loadInitialData() {
  try {
    const [health, branding, repoData] = await Promise.all([
      api('/health'),
      api('/api/v1/branding'),
      api('/api/v1/repositories'),
    ]);
    document.getElementById('backend-badge').textContent = `Backend: ${health.database}`;
    document.getElementById('brand-name').textContent = branding.shortName || branding.platformName;
    document.getElementById('brand-sub').textContent = `${repoData.summary.totalRepositories} Repositories Unified`;
    state.repos = repoData.items || [];
    state.summary = repoData.summary || {};
  } catch {
    document.getElementById('backend-badge').textContent = 'Backend offline';
    document.getElementById('backend-badge').className = 'badge badge-red';
  }
}

function setView(view) {
  state.view = view;
  document.querySelectorAll('.nav-item').forEach((b) => b.classList.toggle('active', b.dataset.view === view));
  const [title, sub] = VIEW_META[view] || ['Unified Platform', ''];
  document.getElementById('view-title').textContent = title;
  document.getElementById('view-subtitle').textContent = sub;
  renderView();
}

async function renderView() {
  const container = document.getElementById('view-container');
  if (state.view === 'overview') return renderOverview(container);
  if (state.view === 'repositories') return renderRepositories(container);
  if (state.view === 'security') return renderSecurity(container);
  if (state.view === 'projects') return renderProjects(container);
  if (state.view === 'operations') return renderOperations(container);
  if (state.view === 'comms') return renderComms(container);
  if (state.view === 'vault') return renderVault(container);
  if (state.view === 'knowledge') return renderKnowledge(container);
  if (state.view === 'devtools') return renderDevTools(container);
  if (state.view === 'ai') return renderAi(container);
}

function requireAuthNotice(el) {
  el.innerHTML = `<div class="card"><h3>Authentication Required</h3><p class="muted">Please click <strong>Sign In / Register</strong> in the top right to access operational data and execute actions.</p></div>`;
}

async function renderOverview(el) {
  const s = state.summary;
  let dash = null;
  let audits = [];
  if (state.token) {
    [dash, audits] = await Promise.all([
      api('/api/v1/dashboard/summary').catch(() => null),
      api('/api/v1/audit-logs').then((r) => r.items || []).catch(() => []),
    ]);
  }
  const categories = Object.entries(s.byCategory || {});
  const profiles = Object.entries(s.byProfile || {});

  el.innerHTML = `
    <div class="grid-4">
      <div class="card">
        <div class="kpi-label">Combined Repositories</div>
        <div class="kpi-value">${esc(s.totalRepositories ?? state.repos.length)}</div>
        <div class="muted">${esc(s.presentOnDisk ?? 0)} cloned on disk</div>
      </div>
      <div class="card">
        <div class="kpi-label">Docker Profiles</div>
        <div class="kpi-value">${esc(profiles.length)}</div>
        <div class="muted">Modular domain stacks</div>
      </div>
      <div class="card">
        <div class="kpi-label">IT Assets &amp; Racks</div>
        <div class="kpi-value">${dash ? esc(dash.assetsCount) : '—'}</div>
        <div class="muted">${dash ? `${esc(dash.racksCount)} racks · ${esc(dash.networksCount)} VLANs` : 'Sign in to view'}</div>
      </div>
      <div class="card">
        <div class="kpi-label">Findings &amp; Scans</div>
        <div class="kpi-value">${dash ? esc(dash.findingsCount) : '—'}</div>
        <div class="muted">${dash ? `${esc(dash.scansCount)} scans executed` : 'Sign in to view'}</div>
      </div>
    </div>

    <div class="grid-2">
      <div class="card">
        <h3>Unified Domain Breakdown &amp; Live Functions</h3>
        <div class="table-wrap">
          <table>
            <thead><tr><th>Domain Category</th><th>Repos</th><th>Active In-App Functions</th><th>Open</th></tr></thead>
            <tbody>
              ${categories.map(([cat, count]) => {
                const targetView = CATEGORY_TO_VIEW[cat] || 'devtools';
                const sampleCaps = [...new Set(state.repos.filter((r) => r.category === cat).flatMap((r) => r.capabilities || []))].slice(0, 4);
                return `<tr>
                  <td><strong>${esc(cat)}</strong></td>
                  <td><span class="badge badge-teal">${esc(count)}</span></td>
                  <td>${sampleCaps.map((c) => `<span class="badge badge-blue" style="margin:2px;">${esc(c)}</span>`).join('')}</td>
                  <td><button class="btn btn-sm btn-primary jump-view-btn" data-view="${esc(targetView)}">Open</button></td>
                </tr>`;
              }).join('')}
            </tbody>
          </table>
        </div>
      </div>
      <div class="card">
        <h3>Compose Profile Architecture</h3>
        <div class="table-wrap">
          <table>
            <thead><tr><th>Profile</th><th>Services</th><th>CLI Command</th></tr></thead>
            <tbody>
              ${profiles.map(([prof, count]) => `
                <tr>
                  <td><strong>${esc(prof)}</strong></td>
                  <td><span class="badge badge-blue">${esc(count)}</span></td>
                  <td class="mono">./unified-platform.sh --profile ${esc(prof)} start</td>
                </tr>`).join('')}
            </tbody>
          </table>
        </div>
      </div>
    </div>

    <div class="card">
      <h3>Recent Platform Activity (Audit &amp; Timesketch Feed)</h3>
      <div class="table-wrap">
        <table>
          <thead><tr><th>Time</th><th>Action</th><th>Table</th><th>Target</th></tr></thead>
          <tbody>
            ${audits.slice(0, 6).map((a) => `<tr><td class="mono">${esc(a.created_at)}</td><td><span class="badge badge-teal">${esc(a.action)}</span></td><td class="mono">${esc(a.entity_table)}</td><td class="mono">${esc(a.entity_id || '—')}</td></tr>`).join('') || '<tr><td colspan="4" class="muted">Sign in and perform actions to populate live audit feed.</td></tr>'}
          </tbody>
        </table>
      </div>
    </div>
  `;

  el.querySelectorAll('.jump-view-btn').forEach((btn) => {
    btn.onclick = () => setView(btn.dataset.view);
  });
}

function renderRepositories(el) {
  const categories = [...new Set(state.repos.map((r) => r.category))].sort();
  const profiles = [...new Set(state.repos.map((r) => r.composeProfile))].sort();
  const q = state.repoFilter.q.toLowerCase();

  const filtered = state.repos.filter((r) => {
    if (state.repoFilter.category && r.category !== state.repoFilter.category) return false;
    if (state.repoFilter.profile && r.composeProfile !== state.repoFilter.profile) return false;
    if (q) {
      const hay = `${r.id} ${r.name} ${r.category} ${r.description} ${r.capabilities.join(' ')}`.toLowerCase();
      if (!hay.includes(q)) return false;
    }
    return true;
  });

  el.innerHTML = `
    <div class="card toolbar">
      <input id="repo-search" type="search" placeholder="Search 61+ repositories (e.g. wazuh, mobsf, ollama)..." value="${esc(state.repoFilter.q)}" style="flex:1; min-width:220px;" />
      <select id="repo-cat">
        <option value="">All Categories</option>
        ${categories.map((c) => `<option value="${esc(c)}" ${state.repoFilter.category === c ? 'selected' : ''}>${esc(c)}</option>`).join('')}
      </select>
      <select id="repo-prof">
        <option value="">All Profiles</option>
        ${profiles.map((p) => `<option value="${esc(p)}" ${state.repoFilter.profile === p ? 'selected' : ''}>${esc(p)}</option>`).join('')}
      </select>
      <span class="badge badge-teal">${filtered.length} shown</span>
    </div>

    <div class="card table-wrap">
      <table>
        <thead>
          <tr><th>Repository</th><th>Functions / Capabilities</th><th>Category</th><th>Commit</th><th>In-App Tool</th></tr>
        </thead>
        <tbody>
          ${filtered.map((r) => {
            const targetView = getTargetViewForRepo(r);
            return `
            <tr>
              <td>
                <strong>${esc(r.name)}</strong>
                <div class="muted">${esc(r.description)}</div>
              </td>
              <td>${(r.capabilities || []).map((c) => `<span class="badge badge-blue" style="margin:2px;">${esc(c)}</span>`).join('') || '<span class="muted">—</span>'}</td>
              <td>${esc(r.category)}</td>
              <td class="mono">${esc(r.describe || r.commit?.slice(0, 7) || '—')}</td>
              <td>
                <div class="toolbar">
                  <button class="btn btn-sm btn-primary open-tool-btn" data-view="${esc(targetView)}">Open Tool &rarr;</button>
                  <button class="btn btn-sm probe-btn" data-id="${esc(r.id)}">Probe</button>
                  <span id="probe-${esc(r.id)}" class="muted"></span>
                </div>
              </td>
            </tr>`;
          }).join('')}
        </tbody>
      </table>
    </div>
  `;

  document.getElementById('repo-search').addEventListener('input', (e) => { state.repoFilter.q = e.target.value; renderRepositories(el); });
  document.getElementById('repo-cat').addEventListener('change', (e) => { state.repoFilter.category = e.target.value; renderRepositories(el); });
  document.getElementById('repo-prof').addEventListener('change', (e) => { state.repoFilter.profile = e.target.value; renderRepositories(el); });
  el.querySelectorAll('.open-tool-btn').forEach((btn) => {
    btn.addEventListener('click', () => setView(btn.dataset.view));
  });
  el.querySelectorAll('.probe-btn').forEach((btn) => {
    btn.addEventListener('click', async () => {
      const id = btn.dataset.id;
      const out = document.getElementById(`probe-${id}`);
      out.textContent = '...';
      try {
        const res = await api(`/api/v1/repositories/${encodeURIComponent(id)}/health`);
        out.textContent = res.state;
      } catch { out.textContent = 'error'; }
    });
  });
}

async function renderSecurity(el) {
  if (!state.token) return requireAuthNotice(el);
  const [findingsRes, scansRes, auditsRes, assetsRes, telemetry] = await Promise.all([
    api('/api/v1/security/findings'),
    api('/api/v1/scans'),
    api('/api/v1/audit-logs'),
    api('/api/v1/assets'),
    api('/api/v1/security/telemetry'),
  ]);
  const assetMap = new Map((assetsRes.items || []).map((a) => [a.id, a]));

  el.innerHTML = `
    <div class="card">
      <h3>Wazuh / Velociraptor Live Host Telemetry</h3>
      <div class="grid-4">
        <div><div class="kpi-label">Hostname</div><strong>${esc(telemetry.hostname)}</strong><div class="muted">${esc(telemetry.platform)} (${esc(telemetry.arch)})</div></div>
        <div><div class="kpi-label">CPU &amp; Load</div><strong>${esc(telemetry.cpuCores)} Cores</strong><div class="muted">Load: ${(telemetry.loadAvg || []).map((n) => n.toFixed(2)).join(', ')}</div></div>
        <div><div class="kpi-label">Memory</div><strong>${esc(telemetry.memory.usedPercent)}% Used</strong><div class="muted">${esc(telemetry.memory.usedMb)} / ${esc(telemetry.memory.totalMb)} MB</div></div>
        <div><div class="kpi-label">Uptime &amp; Runtime</div><strong>${Math.floor(telemetry.uptimeSeconds / 3600)}h</strong><div class="muted">Node ${esc(telemetry.nodeVersion)} · PID ${esc(telemetry.pid)}</div></div>
      </div>
    </div>

    <div class="grid-2">
      <div class="card">
        <h3>Authorized Security &amp; Secret Scanner</h3>
        <div class="form-row">
          <label>Engine (Nmap, Trivy/MobSF SBOM, ZAP/Nuclei HTTP, Gitleaks Secret Scan)</label>
          <select id="scan-engine">
            <option value="nmap">Nmap (Live TCP Port Probe)</option>
            <option value="gitleaks">Gitleaks (Built-in Secret Scanner)</option>
            <option value="trivy">Trivy (Local SBOM &amp; Package Audit)</option>
            <option value="mobsf">MobSF (AndroidManifest &amp; Mobile Audit)</option>
            <option value="zap">OWASP ZAP (HTTP Security Header Audit)</option>
            <option value="nuclei">Nuclei (Template / HTTP Check)</option>
            <option value="wazuh">Wazuh (SIEM/EDR Dispatch)</option>
            <option value="greenbone">Greenbone / OpenVAS (CVE Dispatch)</option>
          </select>
        </div>
        <div class="form-row">
          <label>Linked IT Asset (Cross-Module)</label>
          <select id="scan-asset">
            <option value="">-- Optional: Link to Asset --</option>
            ${(assetsRes.items || []).map((a) => `<option value="${esc(a.id)}">${esc(a.asset_tag)} · ${esc(a.name)}</option>`).join('')}
          </select>
        </div>
        <div class="form-row">
          <label>Authorized Target (host, URL, or repo name)</label>
          <input id="scan-target" type="text" value="localhost" />
        </div>
        <div class="form-row" id="scan-content-wrap">
          <label>Optional Code / Config Snippet (for Gitleaks Secret Scan)</label>
          <textarea id="scan-content" rows="3" placeholder="Paste config/env/code to scan for leaked tokens or keys..."></textarea>
        </div>
        <button id="btn-run-scan" class="btn btn-primary">Execute Authorized Scan</button>
        <div id="scan-msg" class="muted" style="margin-top:8px;"></div>
      </div>

      <div class="card">
        <h3>Recent Scans (${scansRes.items.length})</h3>
        <div class="table-wrap">
          <table>
            <thead><tr><th>Engine</th><th>Target</th><th>Asset</th><th>Status</th></tr></thead>
            <tbody>
              ${scansRes.items.slice(0, 6).map((s) => `
                <tr>
                  <td><strong>${esc(s.engine)}</strong></td>
                  <td class="mono">${esc(s.target)}</td>
                  <td class="mono">${esc(assetMap.get(s.asset_id)?.asset_tag || '—')}</td>
                  <td><span class="badge badge-teal">${esc(s.status)}</span></td>
                </tr>`).join('') || '<tr><td colspan="4" class="muted">No scans yet.</td></tr>'}
            </tbody>
          </table>
        </div>
      </div>
    </div>

    <div class="grid-2">
      <div class="card">
        <h3>Security Findings &amp; TheHive Escalation (${findingsRes.items.length})</h3>
        <div class="table-wrap">
          <table>
            <thead><tr><th>Engine</th><th>Severity</th><th>Title</th><th>Status</th><th>Action</th></tr></thead>
            <tbody>
              ${findingsRes.items.map((f) => `
                <tr>
                  <td>${esc(f.source_engine)}</td>
                  <td><span class="badge ${f.severity === 'critical' || f.severity === 'high' ? 'badge-red' : 'badge-amber'}">${esc(f.severity)}</span></td>
                  <td>${esc(f.title)}</td>
                  <td>${esc(f.status)}</td>
                  <td>${f.status !== 'escalated' ? `<button class="btn btn-sm escalate-btn" data-id="${esc(f.id)}">Escalate &rarr; Incident</button>` : '<span class="badge badge-blue">escalated</span>'}</td>
                </tr>`).join('')}
            </tbody>
          </table>
        </div>
      </div>

      <div class="card">
        <h3>Timesketch Forensic Timeline (${auditsRes.items.length})</h3>
        <div class="table-wrap">
          <table>
            <thead><tr><th>Timestamp</th><th>Action</th><th>Entity</th></tr></thead>
            <tbody>
              ${auditsRes.items.slice(0, 10).map((a) => `<tr><td class="mono">${esc(a.created_at)}</td><td>${esc(a.action)}</td><td class="mono">${esc(a.entity_table)}</td></tr>`).join('') || '<tr><td colspan="3" class="muted">No timeline events yet.</td></tr>'}
            </tbody>
          </table>
        </div>
      </div>
    </div>

    <div class="card">
      <h3>Suricata / Zeek Native Log &amp; IDS Analyzer</h3>
      <textarea id="ids-logs" rows="3" style="width:100%;" placeholder="Paste HTTP access/syslog lines...">192.168.1.50 GET /index.php?id=1 UNION SELECT * FROM users 200
10.0.0.14 POST /login 401 failed password</textarea>
      <div class="toolbar" style="margin-top:8px;">
        <button id="btn-analyze-logs" class="btn btn-primary">Analyze Logs</button>
      </div>
      <pre id="ids-out" class="mono" style="margin-top:10px; background:var(--bg); padding:10px; border-radius:8px; border:1px solid var(--border);">Ready.</pre>
    </div>
  `;

  document.getElementById('btn-run-scan').addEventListener('click', async () => {
    const engine = document.getElementById('scan-engine').value;
    const target = document.getElementById('scan-target').value;
    const content = document.getElementById('scan-content').value;
    const assetId = document.getElementById('scan-asset').value || null;
    const msg = document.getElementById('scan-msg');
    msg.textContent = 'Running scan...';
    try {
      await api('/api/v1/scans', { method: 'POST', body: JSON.stringify({ engine, target, content, assetId }) });
      await refreshNotifications();
      renderSecurity(el);
    } catch (err) { msg.textContent = err.message; }
  });

  el.querySelectorAll('.escalate-btn').forEach((btn) => {
    btn.onclick = async () => {
      await api(`/api/v1/security/findings/${encodeURIComponent(btn.dataset.id)}/escalate`, { method: 'POST' });
      await refreshNotifications();
      renderSecurity(el);
    };
  });

  document.getElementById('btn-analyze-logs').onclick = async () => {
    const logs = document.getElementById('ids-logs').value;
    const res = await api('/api/v1/security/analyze-logs', { method: 'POST', body: JSON.stringify({ logs }) });
    document.getElementById('ids-out').textContent = JSON.stringify(res, null, 2);
  };
}

async function renderProjects(el) {
  if (!state.token) return requireAuthNotice(el);
  const [projRes, workRes] = await Promise.all([
    api('/api/v1/projects'),
    api('/api/v1/work-items'),
  ]);
  const cols = ['open', 'in_progress', 'review', 'done'];

  el.innerHTML = `
    <div class="card toolbar">
      <select id="wi-type"><option value="task">task</option><option value="ticket">ticket</option><option value="incident">incident</option></select>
      <input id="wi-title" placeholder="New task, sprint issue, or incident..." style="flex:1; min-width:220px;" />
      <select id="wi-prio"><option value="low">low</option><option value="medium" selected>medium</option><option value="high">high</option></select>
      <button id="btn-add-wi" class="btn btn-primary">Add Work Item</button>
      <span class="badge badge-blue">${projRes.items.length} Projects</span>
    </div>

    <div class="kanban-board">
      ${cols.map((col) => {
        const items = workRes.items.filter((w) => w.status === col);
        const nextCol = cols[(cols.indexOf(col) + 1) % cols.length];
        return `
          <div class="kanban-col">
            <h4><span>${esc(col.replace('_', ' '))}</span><span class="badge badge-teal">${items.length}</span></h4>
            ${items.map((w) => `
              <div class="kanban-card">
                <div style="display:flex; justify-content:space-between; margin-bottom:4px;">
                  <span class="badge badge-blue">${esc(w.item_type)}</span>
                  <span class="badge ${w.priority === 'high' ? 'badge-red' : 'badge-amber'}">${esc(w.priority)}</span>
                </div>
                <strong>${esc(w.title)}</strong>
                <div class="muted" style="margin:4px 0 8px;">${esc(w.description || '')}</div>
                <button class="btn btn-sm move-wi-btn" data-id="${esc(w.id)}" data-next="${esc(nextCol)}">Move &rarr; ${esc(nextCol)}</button>
              </div>`).join('') || '<div class="muted">Empty</div>'}
          </div>`;
      }).join('')}
    </div>
  `;

  document.getElementById('btn-add-wi').onclick = async () => {
    const itemType = document.getElementById('wi-type').value;
    const title = document.getElementById('wi-title').value;
    const priority = document.getElementById('wi-prio').value;
    if (!title) return;
    await api('/api/v1/work-items', { method: 'POST', body: JSON.stringify({ itemType, title, priority }) });
    renderProjects(el);
  };
  el.querySelectorAll('.move-wi-btn').forEach((btn) => {
    btn.onclick = async () => {
      await api(`/api/v1/work-items/${encodeURIComponent(btn.dataset.id)}`, {
        method: 'PATCH',
        body: JSON.stringify({ status: btn.dataset.next }),
      });
      renderProjects(el);
    };
  });
}

async function renderOperations(el) {
  if (!state.token) return requireAuthNotice(el);
  const [assetsRes, racksRes, netsRes, licRes, dirRes, blockRes, peersRes] = await Promise.all([
    api('/api/v1/assets'),
    api('/api/v1/racks'),
    api('/api/v1/networks'),
    api('/api/v1/licenses'),
    api('/api/v1/directory'),
    api('/api/v1/network/blocklist'),
    api('/api/v1/network/peers'),
  ]);
  const firstRackId = racksRes.items[0]?.id || '';

  el.innerHTML = `
    <div class="grid-2">
      <div class="card">
        <h3>IT Assets (Snipe-IT / GLPI CMDB)</h3>
        <div class="toolbar">
          <input id="asset-tag" placeholder="Tag (e.g. SRV-02)" />
          <input id="asset-name" placeholder="Name" />
          <select id="asset-type"><option value="server">server</option><option value="vm">vm</option><option value="network">network</option><option value="endpoint">endpoint</option><option value="mobile">mobile</option></select>
          <button id="btn-add-asset" class="btn btn-primary">Add</button>
        </div>
        <div class="table-wrap" style="margin-top:12px;">
          <table>
            <thead><tr><th>Tag</th><th>Name</th><th>Type</th><th>Status</th></tr></thead>
            <tbody>
              ${assetsRes.items.map((a) => `<tr><td class="mono">${esc(a.asset_tag)}</td><td>${esc(a.name)}</td><td>${esc(a.asset_type)}</td><td><span class="badge badge-green">${esc(a.status)}</span></td></tr>`).join('')}
            </tbody>
          </table>
        </div>
      </div>

      <div class="card">
        <h3>Rackline 42U Elevation</h3>
        <div class="toolbar" style="margin-bottom:10px;">
          <input id="rack-unit" type="number" min="1" max="42" placeholder="U#" style="width:72px;" />
          <input id="rack-label" placeholder="Device label (e.g. Wazuh Node)" style="flex:1;" />
          <button id="btn-mount-rack" class="btn btn-primary">Mount</button>
        </div>
        ${racksRes.items.map((r) => `
          <div style="margin-bottom:12px;">
            <strong>${esc(r.name || 'Rack')} (${esc(r.total_units || 42)}U)</strong>
            <div style="margin-top:6px;">
              ${(r.units || []).map((u) => `<div class="rack-slot"><span class="mono">U${esc(u.unit_number)}</span><span>${esc(u.label)}</span><span class="badge badge-teal">${esc(u.status)}</span></div>`).join('')}
            </div>
          </div>`).join('')}
      </div>
    </div>

    <div class="grid-2">
      <div class="card">
        <h3>IPAM Networks &amp; Headscale VLANs</h3>
        <div class="toolbar" style="margin-bottom:10px;">
          <input id="net-name" placeholder="VLAN Name" />
          <input id="net-cidr" placeholder="10.30.0.0/24" />
          <input id="net-vlan" type="number" placeholder="VLAN" style="width:80px;" />
          <button id="btn-add-net" class="btn btn-primary">Add VLAN</button>
        </div>
        ${netsRes.items.map((n) => `<div class="rack-slot"><span>${esc(n.name)}</span><span class="mono">${esc(n.cidr)} (VLAN ${esc(n.vlan_id || '-')})</span></div>`).join('')}
      </div>

      <div class="card">
        <h3>Pi-hole DNS Inspector &amp; Sinkhole</h3>
        <div class="toolbar" style="margin-bottom:10px;">
          <input id="dns-domain" value="github.com" style="flex:1;" />
          <select id="dns-type"><option>A</option><option>AAAA</option><option>MX</option><option>TXT</option><option>NS</option></select>
          <button id="btn-dns-lookup" class="btn btn-primary">Resolve</button>
          <button id="btn-dns-block" class="btn btn-secondary">Block Domain</button>
        </div>
        <pre id="dns-out" class="mono" style="background:var(--bg); padding:10px; border-radius:8px; border:1px solid var(--border); min-height:60px;">Ready.</pre>
        <div style="margin-top:8px;">
          ${blockRes.items.map((b) => `<span class="badge badge-red" style="margin-inline-end:6px;">${esc(b.domain)}</span>`).join('')}
        </div>
      </div>
    </div>

    <div class="grid-3">
      <div class="card">
        <h3>Headscale WireGuard Mesh</h3>
        <div class="toolbar" style="margin-bottom:8px;">
          <input id="peer-host" placeholder="node-hostname" style="flex:1;" />
          <button id="btn-add-peer" class="btn btn-primary">Provision</button>
        </div>
        ${peersRes.items.map((p) => `<div class="rack-slot"><span>${esc(p.hostname)}</span><span class="mono">${esc(p.mesh_ip)}</span></div>`).join('')}
      </div>

      <div class="card">
        <h3>Software Licenses (Snipe-IT)</h3>
        <div class="toolbar" style="margin-bottom:8px;">
          <input id="lic-name" placeholder="License Name" style="flex:1;" />
          <input id="lic-seats" type="number" value="10" style="width:70px;" />
          <button id="btn-add-lic" class="btn btn-primary">Add</button>
        </div>
        ${licRes.items.map((l) => `<div class="rack-slot"><span>${esc(l.name)}</span><span class="badge badge-teal">${esc(l.used)}/${esc(l.seats)}</span></div>`).join('')}
      </div>

      <div class="card">
        <h3>People Directory (OrangeHRM)</h3>
        <div class="toolbar" style="margin-bottom:8px;">
          <input id="dir-name" placeholder="Full Name" style="flex:1;" />
          <input id="dir-dept" placeholder="Dept" style="width:90px;" />
          <button id="btn-add-dir" class="btn btn-primary">Add</button>
        </div>
        ${dirRes.items.map((d) => `<div class="rack-slot"><span>${esc(d.name)}</span><span class="badge badge-blue">${esc(d.department)}</span></div>`).join('')}
      </div>
    </div>
  `;

  document.getElementById('btn-add-asset').onclick = async () => {
    const assetTag = document.getElementById('asset-tag').value;
    const name = document.getElementById('asset-name').value;
    const assetType = document.getElementById('asset-type').value;
    if (!assetTag || !name) return;
    await api('/api/v1/assets', { method: 'POST', body: JSON.stringify({ assetTag, name, assetType }) });
    renderOperations(el);
  };
  document.getElementById('btn-mount-rack').onclick = async () => {
    const unitNumber = document.getElementById('rack-unit').value;
    const label = document.getElementById('rack-label').value;
    if (!firstRackId || !unitNumber || !label) return;
    await api(`/api/v1/racks/${encodeURIComponent(firstRackId)}/mount`, { method: 'POST', body: JSON.stringify({ unitNumber, label }) });
    renderOperations(el);
  };
  document.getElementById('btn-add-net').onclick = async () => {
    const name = document.getElementById('net-name').value;
    const cidr = document.getElementById('net-cidr').value;
    const vlanId = document.getElementById('net-vlan').value;
    if (!name || !cidr) return;
    await api('/api/v1/networks', { method: 'POST', body: JSON.stringify({ name, cidr, vlanId }) });
    renderOperations(el);
  };
  document.getElementById('btn-dns-lookup').onclick = async () => {
    const domain = document.getElementById('dns-domain').value;
    const type = document.getElementById('dns-type').value;
    const out = document.getElementById('dns-out');
    try {
      const res = await api('/api/v1/network/dns', { method: 'POST', body: JSON.stringify({ domain, type }) });
      out.textContent = JSON.stringify(res, null, 2);
    } catch (err) { out.textContent = err.message; }
  };
  document.getElementById('btn-dns-block').onclick = async () => {
    const domain = document.getElementById('dns-domain').value;
    if (!domain) return;
    await api('/api/v1/network/blocklist', { method: 'POST', body: JSON.stringify({ domain }) });
    renderOperations(el);
  };
  document.getElementById('btn-add-peer').onclick = async () => {
    const hostname = document.getElementById('peer-host').value;
    if (!hostname) return;
    const res = await api('/api/v1/network/peers', { method: 'POST', body: JSON.stringify({ hostname }) });
    alert(`Provisioned ${res.item.hostname} (${res.item.mesh_ip})\nPrivate Key: ${res.privateKey}`);
    renderOperations(el);
  };
  document.getElementById('btn-add-lic').onclick = async () => {
    const name = document.getElementById('lic-name').value;
    const seats = document.getElementById('lic-seats').value;
    if (!name) return;
    await api('/api/v1/licenses', { method: 'POST', body: JSON.stringify({ name, seats }) });
    renderOperations(el);
  };
  document.getElementById('btn-add-dir').onclick = async () => {
    const name = document.getElementById('dir-name').value;
    const department = document.getElementById('dir-dept').value;
    if (!name) return;
    await api('/api/v1/directory', { method: 'POST', body: JSON.stringify({ name, department }) });
    renderOperations(el);
  };
}

async function renderComms(el) {
  if (!state.token) return requireAuthNotice(el);
  const msgsRes = await api(`/api/v1/comms/messages?channel=${encodeURIComponent(state.chatChannel)}`);
  const channels = ['#general', '#soc-alerts', '#infra-ops', '#bitchat-mesh'];

  el.innerHTML = `
    <div class="grid-2">
      <div class="card">
        <h3>Unified Team Chat &amp; BitChat BLE Mesh</h3>
        <div class="toolbar" style="margin-bottom:10px;">
          ${channels.map((c) => `<button class="btn btn-sm ch-btn ${state.chatChannel === c ? 'btn-primary' : ''}" data-ch="${esc(c)}">${esc(c)}</button>`).join('')}
        </div>
        <div class="chat-feed">
          ${msgsRes.items.map((m) => `
            <div class="chat-msg">
              <div style="display:flex; justify-content:space-between;">
                <strong>${esc(m.sender)}</strong>
                <span class="badge badge-blue">${esc(m.transport)}</span>
              </div>
              <div>${esc(m.body)}</div>
            </div>`).join('') || '<div class="muted">No messages in this channel yet.</div>'}
        </div>
        <div class="toolbar" style="margin-top:10px;">
          <input id="chat-input" placeholder="Send message to ${esc(state.chatChannel)}..." style="flex:1;" />
          <button id="btn-chat-send" class="btn btn-primary">Send</button>
        </div>
      </div>

      <div class="card">
        <h3>Dolphy Hardware &amp; NFC NDEF Lab</h3>
        <p class="muted">Inspect &amp; validate untrusted NFC NDEF payloads with strict URI scheme &amp; size checks.</p>
        <div class="form-row" style="margin-top:10px;">
          <label>NDEF Payload (URI, WIFI:S:..., BEGIN:VCARD, or Text)</label>
          <textarea id="ndef-input" rows="3">WIFI:S:CorpZeroTrust;T:WPA;P:ExampleKey;;</textarea>
        </div>
        <button id="btn-ndef-parse" class="btn btn-primary">Inspect NDEF Payload</button>
        <pre id="ndef-out" class="mono" style="margin-top:10px; background:var(--bg); padding:10px; border-radius:8px; border:1px solid var(--border);">Ready.</pre>
      </div>
    </div>
  `;

  el.querySelectorAll('.ch-btn').forEach((b) => {
    b.onclick = () => { state.chatChannel = b.dataset.ch; renderComms(el); };
  });
  document.getElementById('btn-chat-send').onclick = async () => {
    const body = document.getElementById('chat-input').value;
    if (!body) return;
    await api('/api/v1/comms/messages', {
      method: 'POST',
      body: JSON.stringify({
        channel: state.chatChannel,
        transport: state.chatChannel === '#bitchat-mesh' ? 'ble_mesh' : 'matrix_mattermost',
        body,
      }),
    });
    renderComms(el);
  };
  document.getElementById('btn-ndef-parse').onclick = async () => {
    const payload = document.getElementById('ndef-input').value;
    const out = document.getElementById('ndef-out');
    try {
      const res = await api('/api/v1/hardware/ndef-parse', { method: 'POST', body: JSON.stringify({ payload }) });
      out.textContent = JSON.stringify(res, null, 2);
    } catch (err) { out.textContent = err.message; }
  };
}

async function renderVault(el) {
  let vaultItems = [];
  if (state.token) {
    vaultItems = await api('/api/v1/vault/items').then((r) => r.items || []).catch(() => []);
  }
  el.innerHTML = `
    <div class="card">
      <h3>Encrypted Password Vault (Vaultwarden / Bitwarden / KeePassXC Native)</h3>
      <p class="muted">Secrets are encrypted at rest with AES-256-GCM + scrypt using your Master Passphrase.</p>
      <div class="toolbar" style="margin-top:8px;">
        <input id="v-master" type="password" placeholder="Master Passphrase" value="master-vault-key" />
        <input id="v-title" placeholder="Entry Title (e.g. Prod Root)" />
        <input id="v-user" placeholder="Username" />
        <input id="v-secret" type="password" placeholder="Password / Secret" />
        <button id="btn-v-gen" class="btn btn-secondary">Generate Strong</button>
        <button id="btn-v-save" class="btn btn-primary">Save to Vault</button>
      </div>
      <div id="v-list" style="margin-top:12px;">
        ${vaultItems.map((v) => `
          <div class="rack-slot">
            <span><strong>${esc(v.title)}</strong> (${esc(v.username || 'no user')})</span>
            <div>
              <span id="v-dec-${esc(v.id)}" class="mono muted" style="margin-inline-end:8px;">••••••••</span>
              <button class="btn btn-sm v-dec-btn" data-id="${esc(v.id)}">Unlock</button>
            </div>
          </div>`).join('') || '<p class="muted">No vault entries yet (sign in to store encrypted entries).</p>'}
      </div>
    </div>

    <div class="grid-2">
      <div class="card">
        <h3>2FAuth RFC 6238 TOTP Generator</h3>
        <p class="muted">Secrets are computed in-memory only and never logged or stored in the general database.</p>
        <div class="form-row" style="margin-top:10px;">
          <label>Base32 Secret Key</label>
          <input id="totp-secret" class="mono" value="JBSWY3DPEHPK3PXP" />
        </div>
        <button id="btn-gen-totp" class="btn btn-primary">Generate Live OTP</button>
        <div style="margin-top:14px;">
          <div id="totp-display" class="totp-code">------</div>
          <div id="totp-meta" class="muted"></div>
        </div>
      </div>

      <div class="card">
        <h3>age / Cryptomator Passphrase Encryption (AES-256-GCM)</h3>
        <div class="form-row"><label>Passphrase</label><input id="age-pass" type="password" value="correct-horse-battery" /></div>
        <div class="form-row"><label>Plaintext or UP-AGE-V1 Envelope</label><textarea id="age-text" rows="3" placeholder="Sensitive note or encrypted envelope..."></textarea></div>
        <div class="toolbar">
          <button id="btn-age-enc" class="btn btn-primary">Encrypt</button>
          <button id="btn-age-dec" class="btn btn-secondary">Decrypt</button>
        </div>
        <pre id="age-out" class="mono" style="margin-top:10px; white-space:pre-wrap; word-break:break-all; background:var(--bg); padding:10px; border-radius:8px; border:1px solid var(--border);"></pre>
      </div>
    </div>

    <div class="grid-2">
      <div class="card">
        <h3>OpenSSL Live TLS Certificate Inspector</h3>
        <div class="toolbar" style="margin-bottom:10px;">
          <input id="tls-host" value="github.com" style="flex:1;" />
          <input id="tls-port" type="number" value="443" style="width:90px;" />
          <button id="btn-tls-check" class="btn btn-primary">Inspect TLS</button>
        </div>
        <pre id="tls-out" class="mono" style="background:var(--bg); padding:10px; border-radius:8px; border:1px solid var(--border); max-height:200px; overflow:auto;">Ready.</pre>
      </div>

      <div class="card">
        <h3>OpenSSL Keypair Generator</h3>
        <div class="toolbar" style="margin-bottom:10px;">
          <select id="kp-alg"><option value="ed25519">Ed25519</option><option value="ecdsa">ECDSA P-256</option><option value="rsa">RSA 2048</option></select>
          <button id="btn-kp-gen" class="btn btn-primary">Generate Keypair</button>
        </div>
        <pre id="kp-out" class="mono" style="background:var(--bg); padding:10px; border-radius:8px; border:1px solid var(--border); max-height:200px; overflow:auto;">Ready.</pre>
      </div>
    </div>
  `;

  document.getElementById('btn-v-gen').onclick = async () => {
    if (!state.token) return;
    const res = await api('/api/v1/vault/password-generate', { method: 'POST', body: JSON.stringify({ length: 20 }) });
    const sec = document.getElementById('v-secret');
    sec.type = 'text';
    sec.value = res.password;
  };
  document.getElementById('btn-v-save').onclick = async () => {
    if (!state.token) return;
    const masterPassphrase = document.getElementById('v-master').value;
    const title = document.getElementById('v-title').value;
    const username = document.getElementById('v-user').value;
    const secret = document.getElementById('v-secret').value;
    if (!title || !secret || !masterPassphrase) return;
    await api('/api/v1/vault/items', { method: 'POST', body: JSON.stringify({ title, username, secret, masterPassphrase }) });
    renderVault(el);
  };
  el.querySelectorAll('.v-dec-btn').forEach((b) => {
    b.onclick = async () => {
      const masterPassphrase = document.getElementById('v-master').value;
      const out = document.getElementById(`v-dec-${b.dataset.id}`);
      try {
        const res = await api(`/api/v1/vault/items/${encodeURIComponent(b.dataset.id)}/decrypt`, {
          method: 'POST',
          body: JSON.stringify({ masterPassphrase }),
        });
        out.textContent = res.secret;
      } catch (err) { out.textContent = err.message; }
    };
  });

  document.getElementById('btn-gen-totp').onclick = async () => {
    if (!state.token) { document.getElementById('totp-meta').textContent = 'Sign in first.'; return; }
    try {
      const res = await api('/api/v1/totp/generate', { method: 'POST', body: JSON.stringify({ secret: document.getElementById('totp-secret').value }) });
      document.getElementById('totp-display').textContent = res.code;
      document.getElementById('totp-meta').textContent = `Valid for ${res.remainingSeconds}s`;
    } catch (err) { document.getElementById('totp-meta').textContent = err.message; }
  };
  document.getElementById('btn-age-enc').onclick = async () => {
    const res = await api('/api/v1/crypto/encrypt', { method: 'POST', body: JSON.stringify({ plaintext: document.getElementById('age-text').value, passphrase: document.getElementById('age-pass').value }) });
    document.getElementById('age-out').textContent = res.ciphertext;
  };
  document.getElementById('btn-age-dec').onclick = async () => {
    const res = await api('/api/v1/crypto/decrypt', { method: 'POST', body: JSON.stringify({ ciphertext: document.getElementById('age-text').value, passphrase: document.getElementById('age-pass').value }) });
    document.getElementById('age-out').textContent = res.plaintext;
  };
  document.getElementById('btn-tls-check').onclick = async () => {
    const out = document.getElementById('tls-out');
    try {
      const res = await api('/api/v1/crypto/tls-inspect', { method: 'POST', body: JSON.stringify({ host: document.getElementById('tls-host').value, port: document.getElementById('tls-port').value }) });
      out.textContent = JSON.stringify(res, null, 2);
    } catch (err) { out.textContent = err.message; }
  };
  document.getElementById('btn-kp-gen').onclick = async () => {
    const res = await api('/api/v1/crypto/keygen', { method: 'POST', body: JSON.stringify({ algorithm: document.getElementById('kp-alg').value }) });
    document.getElementById('kp-out').textContent = `${res.publicKey}\n${res.privateKey}`;
  };
}

async function renderKnowledge(el) {
  if (!state.token) return requireAuthNotice(el);
  const [res, diagRes] = await Promise.all([api('/api/v1/knowledge'), api('/api/v1/diagrams')]);
  const d = diagRes.items[0];
  const nodeMap = new Map((d?.nodes || []).map((n) => [n.id, n]));

  el.innerHTML = `
    <div class="card">
      <h3>draw.io / AFFiNE Architecture Topology: ${esc(d?.title || 'Topology')}</h3>
      <svg class="diagram-svg" viewBox="0 0 800 220">
        ${(d?.edges || []).map(([a, b]) => {
          const na = nodeMap.get(a); const nb = nodeMap.get(b);
          if (!na || !nb) return '';
          return `<line x1="${na.x + 80}" y1="${na.y + 20}" x2="${nb.x + 80}" y2="${nb.y + 20}" stroke="#14b8a6" stroke-width="2" />`;
        }).join('')}
        ${(d?.nodes || []).map((n) => `
          <g>
            <rect x="${n.x}" y="${n.y}" width="170" height="40" rx="8" fill="#182330" stroke="#0284c7" stroke-width="1.5" />
            <text x="${n.x + 85}" y="${n.y + 24}" fill="#e6edf3" font-size="11" text-anchor="middle">${esc(n.label)}</text>
          </g>`).join('')}
      </svg>
    </div>

    <div class="card">
      <h3>New Knowledge Article (BookStack / Wiki.js / Docmost / Project NOMAD)</h3>
      <div class="toolbar">
        <input id="kn-cat" value="Runbook" style="width:140px;" />
        <input id="kn-title" placeholder="Article Title" style="flex:1;" />
        <button id="btn-add-kn" class="btn btn-primary">Save Article</button>
      </div>
      <textarea id="kn-content" rows="2" placeholder="Markdown or operational notes..." style="width:100%; margin-top:8px;"></textarea>
    </div>

    <div class="grid-2">
      ${res.items.map((k) => `
        <div class="card">
          <span class="badge badge-teal">${esc(k.category)}</span>
          <h3 style="margin-top:8px;">${esc(k.title)}</h3>
          <p class="muted">${esc(k.content)}</p>
        </div>`).join('')}
    </div>
  `;
  document.getElementById('btn-add-kn').onclick = async () => {
    const category = document.getElementById('kn-cat').value;
    const title = document.getElementById('kn-title').value;
    const content = document.getElementById('kn-content').value;
    if (!title || !content) return;
    await api('/api/v1/knowledge', { method: 'POST', body: JSON.stringify({ category, title, content }) });
    renderKnowledge(el);
  };
}

function renderDevTools(el) {
  el.innerHTML = `
    <div class="grid-2">
      <div class="card">
        <h3>IT-Tools (Built-in Offline Developer Suite)</h3>
        <div class="form-row">
          <label>Input (Text, JSON, JWT, CIDR e.g. 10.10.0.0/24, or Epoch)</label>
          <textarea id="it-input" rows="3" placeholder="Enter text, JSON, JWT, or CIDR..."></textarea>
        </div>
        <div class="toolbar">
          <button class="btn btn-sm" id="it-b64-enc">Base64 Enc</button>
          <button class="btn btn-sm" id="it-b64-dec">Base64 Dec</button>
          <button class="btn btn-sm" id="it-sha256">SHA-256</button>
          <button class="btn btn-sm" id="it-uuid">UUIDv4</button>
          <button class="btn btn-sm" id="it-json">Format JSON</button>
          <button class="btn btn-sm" id="it-jwt">Decode JWT</button>
          <button class="btn btn-sm" id="it-cidr">CIDR Info</button>
          <button class="btn btn-sm" id="it-ts">Timestamp</button>
        </div>
        <div class="form-row" style="margin-top:12px;">
          <label>Output</label>
          <textarea id="it-output" class="mono" rows="6" readonly></textarea>
        </div>
      </div>

      <div class="card">
        <h3>API Studio (Appwrite / REST Runner)</h3>
        <div class="toolbar" style="margin-bottom:10px;">
          <select id="api-method"><option>GET</option><option>POST</option></select>
          <input id="api-url" value="/api/v1/repositories" style="flex:1;" />
          <button id="btn-api-send" class="btn btn-primary">Send</button>
        </div>
        <textarea id="api-resp" class="mono" rows="11" style="width:100%;" readonly></textarea>
      </div>
    </div>
  `;

  const out = document.getElementById('it-output');
  const inp = document.getElementById('it-input');
  document.getElementById('it-b64-enc').onclick = () => { out.value = btoa(unescape(encodeURIComponent(inp.value))); };
  document.getElementById('it-b64-dec').onclick = () => { try { out.value = decodeURIComponent(escape(atob(inp.value.trim()))); } catch (e) { out.value = e.message; } };
  document.getElementById('it-uuid').onclick = () => { out.value = crypto.randomUUID(); };
  document.getElementById('it-json').onclick = () => { try { out.value = JSON.stringify(JSON.parse(inp.value), null, 2); } catch (e) { out.value = e.message; } };
  document.getElementById('it-jwt').onclick = () => {
    try {
      const [, payload] = inp.value.trim().split('.');
      out.value = JSON.stringify(JSON.parse(atob(payload.replace(/-/g, '+').replace(/_/g, '/'))), null, 2);
    } catch { out.value = 'Invalid JWT'; }
  };
  document.getElementById('it-sha256').onclick = async () => {
    const buf = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(inp.value));
    out.value = [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, '0')).join('');
  };
  document.getElementById('it-cidr').onclick = () => {
    const [ip, prefixStr] = inp.value.trim().split('/');
    const prefix = Number(prefixStr);
    if (!ip || !Number.isInteger(prefix) || prefix < 0 || prefix > 32) { out.value = 'Enter valid IPv4 CIDR (e.g. 10.10.0.0/24)'; return; }
    const hosts = prefix >= 31 ? (prefix === 32 ? 1 : 2) : (2 ** (32 - prefix)) - 2;
    out.value = `Network: ${ip}\nPrefix: /${prefix}\nUsable Hosts: ${hosts}`;
  };
  document.getElementById('it-ts').onclick = () => {
    const raw = inp.value.trim();
    const d = raw ? (/^\d+$/.test(raw) ? new Date(Number(raw) * (raw.length <= 10 ? 1000 : 1)) : new Date(raw)) : new Date();
    out.value = `ISO: ${d.toISOString()}\nUnix (s): ${Math.floor(d.getTime() / 1000)}`;
  };
  document.getElementById('btn-api-send').onclick = async () => {
    try {
      const data = await api(document.getElementById('api-url').value, { method: document.getElementById('api-method').value });
      document.getElementById('api-resp').value = JSON.stringify(data, null, 2);
    } catch (err) { document.getElementById('api-resp').value = err.message; }
  };
}

function renderAi(el) {
  if (!state.token) return requireAuthNotice(el);
  el.innerHTML = `
    <div class="card">
      <h3>Local AI Assistant (Ollama + Qdrant RAG Context)</h3>
      <div class="form-row">
        <label>Prompt</label>
        <textarea id="ai-prompt" rows="3" placeholder="Ask about cybersecurity findings, infrastructure runbooks, or code..."></textarea>
      </div>
      <div class="toolbar">
        <label style="display:flex; align-items:center; gap:6px; font-size:13px;">
          <input type="checkbox" id="ai-rag" checked /> Inject Knowledge &amp; Security Findings RAG Context
        </label>
        <button id="btn-ai-send" class="btn btn-primary">Ask Local LLM</button>
      </div>
      <pre id="ai-reply" class="mono" style="margin-top:14px; white-space:pre-wrap; background:var(--bg); padding:12px; border-radius:8px; border:1px solid var(--border);">Ready.</pre>
    </div>
  `;
  document.getElementById('btn-ai-send').onclick = async () => {
    const prompt = document.getElementById('ai-prompt').value;
    const useRag = document.getElementById('ai-rag').checked;
    const box = document.getElementById('ai-reply');
    if (!prompt) return;
    box.textContent = 'Querying Ollama...';
    try {
      const res = await api('/api/v1/ai/chat', { method: 'POST', body: JSON.stringify({ prompt, useRag }) });
      box.textContent = `[${res.provider} · ${res.model} · ${res.connected ? 'connected' : 'offline'} · RAG=${res.ragApplied}]\n\n${res.reply}`;
    } catch (err) { box.textContent = err.message; }
  };
}

async function refreshNotifications() {
  const btn = document.getElementById('btn-notifications');
  if (!state.token) { btn.textContent = 'Alerts (0)'; return; }
  try {
    const res = await api('/api/v1/notifications');
    const unread = (res.items || []).filter((n) => !n.read).length;
    btn.textContent = `Alerts (${unread})`;
  } catch { /* ignore */ }
}

async function renderGlobalSearch(query) {
  const el = document.getElementById('view-container');
  document.getElementById('view-title').textContent = `Global Search: "${query}"`;
  document.getElementById('view-subtitle').textContent = 'Cross-module results across Repositories, Assets, Work Items, Findings & Knowledge';
  if (!state.token) return requireAuthNotice(el);
  const res = await api(`/api/v1/search?q=${encodeURIComponent(query)}`);
  el.innerHTML = `
    <div class="grid-2">
      <div class="card"><h3>Repositories (${res.repositories.length})</h3>${res.repositories.map((r) => `<div class="rack-slot"><strong>${esc(r.name)}</strong><span class="badge badge-teal">${esc(r.category)}</span></div>`).join('') || '<p class="muted">No matches</p>'}</div>
      <div class="card"><h3>IT Assets (${res.assets.length})</h3>${res.assets.map((a) => `<div class="rack-slot"><span class="mono">${esc(a.asset_tag)}</span><span>${esc(a.name)}</span></div>`).join('') || '<p class="muted">No matches</p>'}</div>
      <div class="card"><h3>Work Items &amp; Incidents (${res.workItems.length})</h3>${res.workItems.map((w) => `<div class="rack-slot"><span>${esc(w.title)}</span><span class="badge badge-blue">${esc(w.status)}</span></div>`).join('') || '<p class="muted">No matches</p>'}</div>
      <div class="card"><h3>Findings &amp; Knowledge (${res.findings.length + res.knowledge.length})</h3>${res.findings.map((f) => `<div class="rack-slot"><span>${esc(f.title)}</span><span class="badge badge-red">${esc(f.severity)}</span></div>`).join('')}${res.knowledge.map((k) => `<div class="rack-slot"><span>${esc(k.title)}</span><span class="badge badge-teal">${esc(k.category)}</span></div>`).join('') || '<p class="muted">No matches</p>'}</div>
    </div>
  `;
}

function wireEvents() {
  document.getElementById('global-search').addEventListener('keydown', (e) => {
    if (e.key === 'Enter' && e.target.value.trim()) {
      renderGlobalSearch(e.target.value.trim());
    }
  });
  document.getElementById('btn-notifications').onclick = async () => {
    const el = document.getElementById('view-container');
    if (!state.token) return requireAuthNotice(el);
    const res = await api('/api/v1/notifications');
    document.getElementById('view-title').textContent = 'Unified Notifications';
    document.getElementById('view-subtitle').textContent = 'Platform alerts, high-severity findings & escalations';
    el.innerHTML = `<div class="card">${(res.items || []).map((n) => `<div class="rack-slot"><div><strong>${esc(n.title)}</strong><div class="muted">${esc(n.message)}</div></div><span class="badge ${n.read ? 'badge-blue' : 'badge-amber'}">${n.read ? 'read' : 'unread'}</span></div>`).join('') || '<p class="muted">No notifications</p>'}</div>`;
  };
  document.getElementById('nav-list').addEventListener('click', (e) => {
    const btn = e.target.closest('.nav-item');
    if (btn) setView(btn.dataset.view);
  });
  document.getElementById('btn-lang-en').onclick = () => {
    document.documentElement.dir = 'ltr'; document.documentElement.lang = 'en';
    document.getElementById('btn-lang-en').classList.add('active');
    document.getElementById('btn-lang-ar').classList.remove('active');
  };
  document.getElementById('btn-lang-ar').onclick = () => {
    document.documentElement.dir = 'rtl'; document.documentElement.lang = 'ar';
    document.getElementById('btn-lang-ar').classList.add('active');
    document.getElementById('btn-lang-en').classList.remove('active');
  };

  const dialog = document.getElementById('auth-dialog');
  document.getElementById('btn-open-auth').onclick = () => {
    if (state.token) {
      state.token = ''; state.user = null;
      localStorage.removeItem('up_token'); localStorage.removeItem('up_user');
      updateAuthUI(); renderView();
    } else {
      dialog.showModal();
    }
  };
  document.getElementById('btn-auth-close').onclick = () => dialog.close();

  const handleAuth = async (endpoint) => {
    const username = document.getElementById('auth-username').value.trim();
    const email = document.getElementById('auth-email').value.trim();
    const password = document.getElementById('auth-password').value;
    const errBox = document.getElementById('auth-error');
    errBox.textContent = '';
    try {
      const res = await api(endpoint, {
        method: 'POST',
        body: JSON.stringify({ username, email: email || `${username}@unified.local`, password }),
      });
      state.token = res.token; state.user = res.user;
      localStorage.setItem('up_token', res.token);
      localStorage.setItem('up_user', JSON.stringify(res.user));
      updateAuthUI(); dialog.close(); renderView();
    } catch (err) { errBox.textContent = err.message; }
  };

  document.getElementById('btn-login-submit').onclick = () => handleAuth('/api/v1/auth/login');
  document.getElementById('btn-register-submit').onclick = () => handleAuth('/api/v1/auth/register');
}

updateAuthUI();
wireEvents();
await loadInitialData();
await refreshNotifications();
renderView();
