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
      const HardwareAndServicesScreen(),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index > 4 ? 0 : _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard), label: 'Hub'),
          NavigationDestination(icon: Icon(Icons.shield), label: 'Security'),
          NavigationDestination(icon: Icon(Icons.lock), label: 'Vaults'),
          NavigationDestination(icon: Icon(Icons.dns), label: 'IT/Infra'),
          NavigationDestination(icon: Icon(Icons.build), label: 'IT-Tools'),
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
    final tiles = [
      ('Cybersecurity & MobSF', '${_counts['security_findings'] ?? 0} findings', Icons.shield, 1),
      ('Vaults & 2FAuth', '${(_counts['vault_credentials'] ?? 0) + (_counts['vault_totp'] ?? 0)} items', Icons.lock, 2),
      ('IT Assets, Racks & Tasks', '${(_counts['it_assets'] ?? 0) + (_counts['work_items'] ?? 0)} records', Icons.dns, 3),
      ('IT-Tools (Offline)', '11 utilities ready', Icons.build, 4),
      ('API Studio', '${_counts['api_requests'] ?? 0} requests', Icons.http, 5),
      ('Knowledge & NOMAD', '${_counts['knowledge_items'] ?? 0} docs', Icons.menu_book, 6),
      ('All Services & Hardware', '${_counts['services'] ?? 0} services', Icons.hub, 7),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Unified Cyber & IT Platform'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _refresh),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: ListTile(
                leading: Icon(_serverOnline ? Icons.cloud_done : Icons.cloud_off),
                title: Text(_serverOnline ? 'Server Online (${ServerConfig.baseUrl})' : 'Offline Mode (Local Unified DB)'),
                subtitle: Text(
                  'unified_platform.db • ${_counts['services'] ?? 0} services • ${_counts['sync_pending'] ?? 0} pending sync',
                ),
              ),
            ),
            const SizedBox(height: 12),
            ...tiles.map(
              (t) => Card(
                child: ListTile(
                  leading: Icon(t.$3),
                  title: Text(t.$1),
                  subtitle: Text(t.$2),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => widget.onNavigate(t.$4),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
