// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../core/config/server_config.dart';
import '../core/database/unified_repository.dart';
import '../core/sync/sync_client.dart';
import '../modules/api_studio/api_studio_screen.dart';
import '../modules/comms/comms_ai_screen.dart';
import '../modules/hardware_comms/hardware_comms_screen.dart';
import '../modules/it_tools/it_tools_screen.dart';
import '../modules/knowledge/knowledge_screen.dart';
import '../modules/operations/operations_screen.dart';
import '../modules/security/security_screen.dart';
import '../modules/vault/vault_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  void _pushScreen(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  void _openModuleIndex(int idx) {
    switch (idx) {
      case 0:
      case 1:
      case 2:
      case 3:
        setState(() => _index = idx);
        break;
      case 4:
        _pushScreen(const ItToolsScreen());
        break;
      case 5:
        _pushScreen(const ApiStudioScreen());
        break;
      case 6:
        _pushScreen(const KnowledgeScreen());
        break;
      case 7:
        _pushScreen(HardwareAndServicesScreen(
          onOpenModule: (target) {
            Navigator.of(context).pop();
            _openModuleIndex(target);
          },
        ));
        break;
      case 8:
        _pushScreen(const CommsAiScreen());
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _DashboardHome(onSwitchTab: (i) => setState(() => _index = i), onPush: _pushScreen, onOpenModule: _openModuleIndex),
      const SecurityScreen(initialSection: 'nmap'),
      const VaultScreen(),
      const OperationsScreen(initialSection: 'rackline'),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.grid_view_rounded), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.security), label: 'Security'),
          NavigationDestination(icon: Icon(Icons.enhanced_encryption), label: 'Vault'),
          NavigationDestination(icon: Icon(Icons.dns), label: 'Ops'),
        ],
      ),
    );
  }
}

class _LaunchTile {
  final String group;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _LaunchTile(this.group, this.title, this.subtitle, this.icon, this.color, this.onTap);
}

class _DashboardHome extends StatefulWidget {
  final ValueChanged<int> onSwitchTab;
  final ValueChanged<Widget> onPush;
  final ValueChanged<int> onOpenModule;
  const _DashboardHome({required this.onSwitchTab, required this.onPush, required this.onOpenModule});

  @override
  State<_DashboardHome> createState() => _DashboardHomeState();
}

class _DashboardHomeState extends State<_DashboardHome> {
  Map<String, int> _counts = {};
  bool _serverOnline = false;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openServerSyncSheet() async {
    final urlCtrl = TextEditingController(text: ServerConfig.baseUrl);
    final userCtrl = TextEditingController(text: ServerConfig.username ?? '');
    final passCtrl = TextEditingController();
    String statusMsg = ServerConfig.jwtToken != null
        ? 'Authenticated as ${ServerConfig.username}'
        : 'Not authenticated (local SQLite active)';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Control Plane & Web Sync', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              TextField(controller: urlCtrl, decoration: const InputDecoration(labelText: 'Server Base URL', isDense: true)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: TextField(controller: userCtrl, decoration: const InputDecoration(labelText: 'Username', isDense: true))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: passCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Password', isDense: true))),
                ],
              ),
              const SizedBox(height: 8),
              Text(statusMsg, style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        try {
                          final token = await SyncClient.instance.authenticate(
                            baseUrl: urlCtrl.text.trim(),
                            username: userCtrl.text.trim(),
                            password: passCtrl.text,
                          );
                          final syncRes = await SyncClient.instance.syncIfOnline(
                            baseUrl: urlCtrl.text.trim(),
                            jwtToken: token,
                            deviceId: 'flutter-mobile',
                          );
                          setSheetState(() => statusMsg =
                              'Signed in & synced (pushed ${syncRes.pushed}, pulled ${syncRes.pulled} from Web)');
                          _refresh();
                        } catch (e) {
                          setSheetState(() => statusMsg = 'Auth error: $e');
                        }
                      },
                      child: const Text('Sign In & Sync'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: () async {
                        final token = ServerConfig.jwtToken;
                        if (token == null) {
                          setSheetState(() => statusMsg = 'Sign in first before syncing');
                          return;
                        }
                        try {
                          final syncRes = await SyncClient.instance.syncIfOnline(
                            baseUrl: urlCtrl.text.trim(),
                            jwtToken: token,
                            deviceId: 'flutter-mobile',
                          );
                          setSheetState(() => statusMsg =
                              'Synced with Web: pushed ${syncRes.pushed}, pulled ${syncRes.pulled}');
                          _refresh();
                        } catch (e) {
                          setSheetState(() => statusMsg = 'Sync error: $e');
                        }
                      },
                      child: const Text('Sync Now'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    urlCtrl.dispose();
    userCtrl.dispose();
    passCtrl.dispose();
  }

  Future<void> _refresh() async {
    final c = await UnifiedRepository.instance.getDashboardCounts();
    final online = await SyncClient.instance.isServerReachable();
    if (mounted) {
      setState(() {
        _counts = c;
        _serverOnline = online;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const cyan = Color(0xFF00E5C3);
    const blue = Color(0xFF0EA5E9);
    const red = Color(0xFFFF4D5A);
    const amber = Color(0xFFF59E0B);
    const muted = Color(0xFF7B8DA6);

    final tiles = [
      _LaunchTile('Cybersecurity', 'Nmap Scanner', 'Port & service discovery', Icons.track_changes, red,
          () => widget.onPush(const SecurityScreen(initialSection: 'nmap'))),
      _LaunchTile('Cybersecurity', 'Authorized Probe', 'Full DNS/TLS/HTTP report', Icons.radar, red,
          () => widget.onPush(const SecurityScreen(initialSection: 'probe'))),
      _LaunchTile('Cybersecurity', 'Findings & TheHive', '${_counts['security_findings'] ?? 0} findings', Icons.shield, red,
          () => widget.onPush(const SecurityScreen(initialSection: 'findings'))),
      _LaunchTile('Cybersecurity', 'Gitleaks & MobSF', 'Secrets & mobile audit', Icons.bug_report, red,
          () => widget.onPush(const SecurityScreen(initialSection: 'gitleaks'))),
      _LaunchTile('Infrastructure & IT', 'Rackline 42U', 'Rack diagram & cabling', Icons.view_module, blue,
          () => widget.onPush(const OperationsScreen(initialSection: 'rackline'))),
      _LaunchTile('Infrastructure & IT', 'Tickets & Tasks', 'Support & incidents', Icons.confirmation_number, blue,
          () => widget.onPush(const OperationsScreen(initialSection: 'tickets'))),
      _LaunchTile('Infrastructure & IT', 'IT Assets', '${_counts['it_assets'] ?? 0} assets', Icons.dns, blue,
          () => widget.onPush(const OperationsScreen(initialSection: 'assets'))),
      _LaunchTile('Vault & Privacy', 'Vault & KeePass', '${_counts['vault_credentials'] ?? 0} credentials', Icons.enhanced_encryption, cyan,
          () => widget.onSwitchTab(2)),
      _LaunchTile('Vault & Privacy', 'age Crypto & DNS', 'Encrypt & Pi-hole DNS', Icons.lock, cyan,
          () => widget.onPush(const CommsAiScreen(initialTab: 2))),
      _LaunchTile('Developer, AI & Comms', '86 IT-Tools', 'All upstream utilities', Icons.terminal, amber,
          () => widget.onPush(const ItToolsScreen())),
      _LaunchTile('Developer, AI & Comms', 'API Studio', '${_counts['api_requests'] ?? 0} requests', Icons.http, blue,
          () => widget.onPush(const ApiStudioScreen())),
      _LaunchTile('Developer, AI & Comms', 'AI Assistant', 'Ollama & local RAG', Icons.auto_awesome, cyan,
          () => widget.onPush(const CommsAiScreen(initialTab: 1))),
      _LaunchTile('Developer, AI & Comms', 'Chat & BitChat', 'Team ops & BLE mesh', Icons.forum, cyan,
          () => widget.onPush(const CommsAiScreen(initialTab: 0))),
      _LaunchTile('Developer, AI & Comms', 'Knowledge & NOMAD', '${_counts['knowledge_items'] ?? 0} docs', Icons.menu_book, blue,
          () => widget.onPush(const KnowledgeScreen())),
      _LaunchTile('Developer, AI & Comms', 'All 73 Repos & NFC', '${_counts['services'] ?? 0} modules', Icons.hub, amber,
          () => widget.onOpenModule(7)),
    ];

    final q = _searchCtrl.text.trim().toLowerCase();
    final visible = q.isEmpty
        ? tiles
        : tiles.where((t) => '${t.group} ${t.title} ${t.subtitle}'.toLowerCase().contains(q)).toList();

    final groups = <String>[];
    for (final t in visible) {
      if (!groups.contains(t.group)) groups.add(t.group);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.shield_outlined, color: cyan, size: 20),
            SizedBox(width: 8),
            Text('AEGIS // SECOPS', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: 1.0)),
          ],
        ),
        actions: [
          IconButton(icon: const Icon(Icons.sync_lock, color: cyan), tooltip: 'Server & Web Sync', onPressed: _openServerSyncSheet),
          IconButton(icon: const Icon(Icons.refresh, color: cyan), onPressed: _refresh),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            // Clean Status Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: _serverOnline ? cyan : amber, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _serverOnline ? 'ONLINE • ${ServerConfig.baseUrl}' : 'OFFLINE • Local Encrypted SQLite',
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '${_counts['services'] ?? 0} repos • ${_counts['sync_pending'] ?? 0} pending sync',
                            style: const TextStyle(fontSize: 11.5, color: muted),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: _openServerSyncSheet,
                      icon: const Icon(Icons.sync, size: 16),
                      label: const Text('Sync'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            // Quick Filter
            TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Jump to tool (Nmap, Rackline, KeePass, AI, IT-Tools)...',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 14),
            // Clean Grouped Flat Tiles
            for (final group in groups) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 8, top: 4),
                child: Text(
                  group.toUpperCase(),
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.0, color: muted),
                ),
              ),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.55,
                children: visible
                    .where((t) => t.group == group)
                    .map((t) => InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: t.onTap,
                          child: Card(
                            margin: EdgeInsets.zero,
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Icon(t.icon, color: t.color, size: 22),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(t.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                                      Text(t.subtitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 11, color: muted)),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ))
                    .toList(),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}
