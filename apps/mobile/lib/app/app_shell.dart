// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../core/config/server_config.dart';
import '../core/database/unified_repository.dart';
import '../core/sync/sync_client.dart';
import '../modules/api_studio/api_studio_screen.dart';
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

  @override
  Widget build(BuildContext context) {
    final pages = [
      _DashboardHome(onNavigate: (i) => setState(() => _index = i)),
      const SecurityScreen(),
      const VaultScreen(),
      const OperationsScreen(),
      const ItToolsScreen(),
      const ApiStudioScreen(),
      const KnowledgeScreen(),
      HardwareAndServicesScreen(onOpenModule: (i) => setState(() => _index = i)),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index > 4 ? 0 : _index,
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
      ('RED/BLUE TEAM', 'Threat Ops & MobSF', '${_counts['security_findings'] ?? 0} findings', Icons.security, red, 1),
      ('ZERO-TRUST', 'Vaults & 2FAuth', '${(_counts['vault_credentials'] ?? 0) + (_counts['vault_totp'] ?? 0)} secrets', Icons.enhanced_encryption, cyan, 2),
      ('DCIM / ITSM', 'Assets, Racks & Tasks', '${(_counts['it_assets'] ?? 0) + (_counts['work_items'] ?? 0)} records', Icons.dns, blue, 3),
      ('OFFLINE LAB', 'IT-Tools Suite', '11 utilities', Icons.terminal, cyan, 4),
      ('API / REST', 'API Studio', '${_counts['api_requests'] ?? 0} requests', Icons.http, blue, 5),
      ('NOMAD DOCS', 'Runbooks & Knowledge', '${_counts['knowledge_items'] ?? 0} docs', Icons.menu_book, cyan, 6),
      ('BLE / NFC', 'BitChat & Dolphy', '${_counts['services'] ?? 0} modules', Icons.hub, blue, 7),
    ];

    return Scaffold(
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
                        Text(
                          _serverOnline ? 'CONTROL PLANE ONLINE' : 'AIR-GAPPED LOCAL DB MODE',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.9,
                            color: cyan,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _serverOnline ? ServerConfig.baseUrl : 'unified_platform.db (SQLite Encrypted)',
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
                childAspectRatio: 1.18,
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
