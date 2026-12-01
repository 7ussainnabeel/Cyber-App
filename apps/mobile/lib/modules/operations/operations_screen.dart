// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../../core/database/unified_repository.dart';

class OperationsScreen extends StatefulWidget {
  const OperationsScreen({super.key});

  @override
  State<OperationsScreen> createState() => _OperationsScreenState();
}

class _OperationsScreenState extends State<OperationsScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _repo = UnifiedRepository.instance;
  List<Map<String, dynamic>> _assets = [];
  List<Map<String, dynamic>> _workItems = [];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final assets = await _repo.listAll('it_assets', orderBy: 'id DESC');
    final work = await _repo.listAll('work_items', orderBy: 'id DESC');
    if (mounted) {
      setState(() {
        _assets = assets;
        _workItems = work;
      });
    }
  }

  Future<void> _addAssetDialog() async {
    final tagCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final ipCtrl = TextEditingController();
    final locCtrl = TextEditingController();
    String type = 'server';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add IT Asset / Rack / VM'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: tagCtrl, decoration: const InputDecoration(labelText: 'Asset Tag (e.g. RACK-01)')),
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Name')),
              DropdownButtonFormField<String>(
                initialValue: type,
                items: const ['server', 'rack', 'network', 'endpoint', 'mobile', 'vm']
                    .map((t) => DropdownMenuItem(value: t, child: Text(t.toUpperCase())))
                    .toList(),
                onChanged: (v) => type = v ?? type,
                decoration: const InputDecoration(labelText: 'Type'),
              ),
              TextField(controller: ipCtrl, decoration: const InputDecoration(labelText: 'IP Address (optional)')),
              TextField(controller: locCtrl, decoration: const InputDecoration(labelText: 'Location / Rack U')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );

    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      await _repo.insertRow('it_assets', {
        'asset_tag': tagCtrl.text.trim().isEmpty ? 'AST-${DateTime.now().millisecondsSinceEpoch % 10000}' : tagCtrl.text.trim(),
        'name': nameCtrl.text.trim(),
        'asset_type': type,
        'ip_address': ipCtrl.text.trim(),
        'location': locCtrl.text.trim(),
        'status': 'active',
        'updated_at': DateTime.now().toIso8601String(),
      });
      await _load();
    }
  }

  Future<void> _addWorkItemDialog() async {
    final titleCtrl = TextEditingController();
    String itemType = 'task';
    String priority = 'medium';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Task / Support Ticket'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: itemType,
              items: const ['task', 'ticket', 'incident']
                  .map((t) => DropdownMenuItem(value: t, child: Text(t.toUpperCase())))
                  .toList(),
              onChanged: (v) => itemType = v ?? itemType,
              decoration: const InputDecoration(labelText: 'Type'),
            ),
            DropdownButtonFormField<String>(
              initialValue: priority,
              items: const ['low', 'medium', 'high', 'critical']
                  .map((t) => DropdownMenuItem(value: t, child: Text(t.toUpperCase())))
                  .toList(),
              onChanged: (v) => priority = v ?? priority,
              decoration: const InputDecoration(labelText: 'Priority'),
            ),
            TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );

    if (ok == true && titleCtrl.text.trim().isNotEmpty) {
      await _repo.insertRow('work_items', {
        'item_type': itemType,
        'title': titleCtrl.text.trim(),
        'priority': priority,
        'status': 'open',
        'created_at': DateTime.now().toIso8601String(),
      });
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('IT, Infra & Projects'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(icon: Icon(Icons.dns), text: 'Assets & Racks'),
            Tab(icon: Icon(Icons.task_alt), text: 'Tasks & Tickets'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _tabs.index == 0 ? _addAssetDialog() : _addWorkItemDialog(),
        child: const Icon(Icons.add),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _assets.isEmpty
              ? const Center(child: Text('No IT assets or racks recorded yet.'))
              : ListView.builder(
                  itemCount: _assets.length,
                  itemBuilder: (_, i) {
                    final a = _assets[i];
                    return ListTile(
                      leading: const Icon(Icons.storage),
                      title: Text('${a['name']} (${a['asset_tag']})'),
                      subtitle: Text('${a['asset_type']} • ${a['ip_address'] ?? 'no IP'} • ${a['location'] ?? ''}'),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          await _repo.deleteById('it_assets', a['id']);
                          await _load();
                        },
                      ),
                    );
                  },
                ),
          _workItems.isEmpty
              ? const Center(child: Text('No tasks or support tickets yet.'))
              : ListView.builder(
                  itemCount: _workItems.length,
                  itemBuilder: (_, i) {
                    final w = _workItems[i];
                    return ListTile(
                      leading: Chip(label: Text((w['item_type'] as String).toUpperCase())),
                      title: Text(w['title'] as String),
                      subtitle: Text('Priority: ${w['priority']} • Status: ${w['status']}'),
                      trailing: IconButton(
                        icon: const Icon(Icons.check_circle_outline),
                        onPressed: () async {
                          final next = w['status'] == 'done' ? 'open' : 'done';
                          await _repo.updateRow('work_items', {'status': next}, 'id = ?', [w['id']]);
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
