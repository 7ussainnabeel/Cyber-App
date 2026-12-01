// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../../core/database/unified_repository.dart';

class KnowledgeScreen extends StatefulWidget {
  const KnowledgeScreen({super.key});

  @override
  State<KnowledgeScreen> createState() => _KnowledgeScreenState();
}

class _KnowledgeScreenState extends State<KnowledgeScreen> {
  final _repo = UnifiedRepository.instance;
  final _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load([String query = '']) async {
    final q = query.trim();
    final rows = q.isEmpty
        ? await _repo.listAll('knowledge_items', orderBy: 'id DESC')
        : await _repo.listAll(
            'knowledge_items',
            where: 'title LIKE ? OR content LIKE ? OR category LIKE ? OR tags LIKE ?',
            whereArgs: ['%$q%', '%$q%', '%$q%', '%$q%'],
            orderBy: 'id DESC',
          );
    if (mounted) setState(() => _items = rows);
  }

  Future<void> _addKnowledgeDialog() async {
    final catCtrl = TextEditingController(text: 'Notes');
    final titleCtrl = TextEditingController();
    final contentCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Knowledge / Cheat Sheet'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: catCtrl, decoration: const InputDecoration(labelText: 'Category (Linux, NOMAD, AFFiNE, etc.)')),
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title')),
              TextField(controller: contentCtrl, maxLines: 5, decoration: const InputDecoration(labelText: 'Content / Commands')),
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
      await _repo.insertRow('knowledge_items', {
        'category': catCtrl.text.trim().isEmpty ? 'General' : catCtrl.text.trim(),
        'title': titleCtrl.text.trim(),
        'content': contentCtrl.text,
        'is_offline_pinned': 1,
        'updated_at': DateTime.now().toIso8601String(),
      });
      await _load(_searchCtrl.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Knowledge & Cheat Sheets')),
      floatingActionButton: FloatingActionButton(
        onPressed: _addKnowledgeDialog,
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchCtrl,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search offline Linux, Security, NOMAD & Docs...',
                border: OutlineInputBorder(),
              ),
              onChanged: _load,
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: _items.length,
              itemBuilder: (_, i) {
                final k = _items[i];
                return ExpansionTile(
                  leading: Chip(label: Text(k['category'] as String)),
                  title: Text(k['title'] as String),
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: SelectableText(
                          k['content'] as String,
                          style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
