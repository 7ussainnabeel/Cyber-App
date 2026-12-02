// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../../core/database/unified_repository.dart';

class HardwareAndServicesScreen extends StatefulWidget {
  final ValueChanged<int>? onOpenModule;
  const HardwareAndServicesScreen({super.key, this.onOpenModule});

  @override
  State<HardwareAndServicesScreen> createState() => _HardwareAndServicesScreenState();
}

class _HardwareAndServicesScreenState extends State<HardwareAndServicesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _repo = UnifiedRepository.instance;
  List<Map<String, dynamic>> _services = [];
  List<Map<String, dynamic>> _hwRecords = [];
  String _categoryFilter = 'All';

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _tabs.addListener(() {
      if (mounted) setState(() {});
    });
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final svcs = await _repo.listAll('services', orderBy: 'category ASC, name ASC');
    final hw = await _repo.listAll('hardware_records', orderBy: 'id DESC');
    if (mounted) {
      setState(() {
        _services = svcs;
        _hwRecords = hw;
      });
    }
  }

  int? _moduleIndexForService(Map<String, dynamic> svc) {
    final id = (svc['id'] as String?) ?? '';
    final cat = (svc['category'] as String?) ?? '';
    if (id == 'it_tools') return 4;
    if (id == 'appwrite') return 5;
    if (cat == 'Cybersecurity' || cat == 'Mobile Security') return 1;
    if (cat == 'Identity & Vault' || cat == 'Privacy & Crypto') return 2;
    if (cat == 'Project & IT Mgmt' || cat == 'IT & Infrastructure') return 3;
    if (cat == 'Knowledge & Docs') return 6;
    return null;
  }

  Future<void> _configureEndpointDialog(Map<String, dynamic> svc) async {
    final ctrl = TextEditingController(text: (svc['endpoint_url'] as String?) ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Configure ${svc['name']}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Upstream: ${svc['upstream_url']}', style: const TextStyle(fontSize: 12)),
            const SizedBox(height: 8),
            TextField(
              controller: ctrl,
              decoration: const InputDecoration(
                labelText: 'Self-Hosted Endpoint URL',
                hintText: 'https://192.168.1.10:8443',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );

    if (ok == true) {
      await _repo.updateRow(
        'services',
        {
          'endpoint_url': ctrl.text.trim(),
          'status': ctrl.text.trim().isEmpty ? 'configured' : 'endpoint_set',
          'updated_at': DateTime.now().toIso8601String(),
        },
        'id = ?',
        [svc['id']],
      );
      await _load();
    }
  }

  Future<void> _addHardwareRecordDialog() async {
    String module = 'nfc';
    final titleCtrl = TextEditingController();
    final payloadCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save NFC / Dolphy / BitChat Record'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: module,
                items: const ['nfc', 'dolphy', 'bitchat']
                    .map((m) => DropdownMenuItem(value: m, child: Text(m.toUpperCase())))
                    .toList(),
                onChanged: (v) => module = v ?? module,
                decoration: const InputDecoration(labelText: 'Hardware Module'),
              ),
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Profile / Capture Name')),
              TextField(controller: payloadCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'Payload / Hex / Message')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );

    if (ok == true && titleCtrl.text.trim().isNotEmpty) {
      await _repo.insertRow('hardware_records', {
        'module': module,
        'title': titleCtrl.text.trim(),
        'payload': payloadCtrl.text,
        'created_at': DateTime.now().toIso8601String(),
      });
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = ['All', ...{for (final s in _services) s['category'] as String}];
    final filtered = _categoryFilter == 'All'
        ? _services
        : _services.where((s) => s['category'] == _categoryFilter).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Services & Hardware Lab'),
        bottom: TabBar(
          controller: _tabs,
          tabs: [
            Tab(icon: const Icon(Icons.hub), text: 'All Services (${_services.length})'),
            const Tab(icon: Icon(Icons.nfc), text: 'NFC / Dolphy / BitChat'),
          ],
        ),
      ),
      floatingActionButton: _tabs.index == 1
          ? FloatingActionButton(onPressed: _addHardwareRecordDialog, child: const Icon(Icons.add))
          : null,
      body: TabBarView(
        controller: _tabs,
        children: [
          Column(
            children: [
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  children: categories
                      .map((c) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(c),
                              selected: _categoryFilter == c,
                              onSelected: (_) => setState(() => _categoryFilter = c),
                            ),
                          ))
                      .toList(),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: filtered.length,
                  itemBuilder: (_, i) {
                    final s = filtered[i];
                    final targetIdx = _moduleIndexForService(s);
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: ListTile(
                        title: Text(s['name'] as String, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text('${s['category']} • ${s['notes'] ?? ''}'),
                        trailing: FilledButton.tonal(
                          onPressed: () {
                            if (targetIdx != null && widget.onOpenModule != null) {
                              widget.onOpenModule!(targetIdx);
                            } else {
                              _tabs.animateTo(1);
                            }
                          },
                          child: const Text('Open'),
                        ),
                        onTap: () => _configureEndpointDialog(s),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
          _hwRecords.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'No NFC profiles, Dolphy captures, or BitChat logs yet.\nTap + to store a record in the unified database.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ListView.builder(
                  itemCount: _hwRecords.length,
                  itemBuilder: (_, i) {
                    final r = _hwRecords[i];
                    return ListTile(
                      leading: Chip(label: Text((r['module'] as String).toUpperCase())),
                      title: Text(r['title'] as String),
                      subtitle: Text(r['payload'] as String),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          await _repo.deleteById('hardware_records', r['id']);
                          await _load();
                        },
                      ),
                    );
                  },
                ),
        ],
      ),
    );
  }
}
