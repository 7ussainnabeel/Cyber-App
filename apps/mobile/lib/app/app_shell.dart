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

  void _openModule(int idx) {
    if (idx <= 4) {
      setState(() => _index = idx);
      return;
    }
    final Widget screen = switch (idx) {
      5 => const ApiStudioScreen(),
      6 => const KnowledgeScreen(),
      7 => HardwareAndServicesScreen(
          onOpenModule: (target) {
            Navigator.of(context).pop();
            _openModule(target);
          },
        ),
      8 => const CommsAiScreen(),
      _ => const SecurityScreen(),
    };
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _DashboardHome(onNavigate: _openModule),
      const SecurityScreen(),
      const VaultScreen(),
      const OperationsScreen(),
      const ItToolsScreen(),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.radar), label: 'SOC Hub'),
          NavigationDestination(icon: Icon(Icons.security), label: 'Threat Ops'),
          NavigationDestination(icon: Icon(Icons.enhanced_encryption), label: 'Vault'),
          NavigationDestination(icon: Icon(Icons.dns), label: 'DCIM/Ops'),
          NavigationDestination(icon: Icon(Icons.terminal), label: 'IT-Tools'),
        ],
      ),
    );
  }
}

class _DashboardHome extends StatefulWidget {
  final ValueChanged<int> onNavigate;
  const _DashboardHome({required this.onNavigate});

  @override
  State<_DashboardHome> createState() => _DashboardHomeState();
}

class _DashboardHomeState extends State<_DashboardHome> {
  Map<String, int> _counts = {};
  bool _serverOnline = false;

  @override
  void initState() {
    super.initState();
    _refresh();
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
    const muted = Color(0xFF7B8DA6);

    final modules = [
      ('RED/BLUE TEAM', 'Threat Ops & Nmap', '${_counts['security_findings'] ?? 0} findings', Icons.security, red, 1),
      ('ZERO-TRUST', 'Vaults, KeePass & 2FA', '${(_counts['vault_credentials'] ?? 0) + (_counts['vault_totp'] ?? 0)} secrets', Icons.enhanced_encryption, cyan, 2),
      ('DCIM / ITSM', 'Rackline & Tickets', '${(_counts['it_assets'] ?? 0) + (_counts['work_items'] ?? 0)} records', Icons.dns, blue, 3),
      ('OFFLINE LAB', '86 IT-Tools Suite', 'All upstream tools', Icons.terminal, cyan, 4),
      ('API / REST', 'API Studio', '${_counts['api_requests'] ?? 0} requests', Icons.http, blue, 5),
      ('NOMAD DOCS', 'Runbooks & Knowledge', '${_counts['knowledge_items'] ?? 0} docs', Icons.menu_book, cyan, 6),
      ('COMMS / AI', 'Chat, Ollama & Crypto', 'Mesh, AI & DNS', Icons.auto_awesome, cyan, 8),
      ('73 MODULES', 'All Repos & NFC Lab', '${_counts['services'] ?? 0} modules', Icons.hub, blue, 7),
    ];

    return Scaffold(
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              const ListTile(
                leading: Icon(Icons.shield_outlined, color: cyan),
                title: Text('AEGIS // SECOPS', style: TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text('73-Repo Unified Mobile Platform'),
              ),
              const Divider(),
              ...modules.map((m) => ListTile(
                    leading: Icon(m.$4, color: m.$5),
                    title: Text(m.$2),
                    subtitle: Text(m.$3, style: const TextStyle(fontSize: 11.5)),
                    onTap: () {
                      Navigator.pop(context);
                      widget.onNavigate(m.$6);
                    },
                  )),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.sync_lock, color: cyan),
                title: const Text('Server Connection & Sync'),
                onTap: () {
                  Navigator.pop(context);
                  _openServerSyncSheet();
                },
              ),
            ],
          ),
        ),
      ),
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.shield_outlined, color: cyan, size: 20),
            SizedBox(width: 8),
            Text(
              'AEGIS // SECOPS',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: 1.1),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.sync_lock, color: cyan),
            tooltip: 'Server & Web Sync',
            onPressed: _openServerSyncSheet,
          ),
          IconButton(icon: const Icon(Icons.refresh, color: cyan), onPressed: _refresh),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: _serverOnline ? cyan : const Color(0xFFF59E0B),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _serverOnline ? 'CONTROL PLANE ONLINE' : 'AIR-GAPPED LOCAL DB MODE',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.9,
                              color: cyan,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _openServerSyncSheet,
                          icon: const Icon(Icons.sync, size: 16),
                          label: const Text('Sync'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _serverOnline ? ServerConfig.baseUrl : 'unified_platform.db (Local Offline SQLite)',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_counts['services'] ?? 0} unified modules • ${_counts['sync_pending'] ?? 0} pending outbox sync',
                      style: const TextStyle(fontSize: 12, color: muted),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.22,
              ),
              itemCount: modules.length,
              itemBuilder: (context, idx) {
                final m = modules[idx];
                return InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => widget.onNavigate(m.$6),
                  child: Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Icon(m.$4, color: m.$5, size: 22),
                              Text(
                                m.$1,
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.7,
                                  color: m.$5,
                                ),
                              ),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.$2,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                m.$3,
                                style: const TextStyle(fontSize: 11.5, color: muted),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
