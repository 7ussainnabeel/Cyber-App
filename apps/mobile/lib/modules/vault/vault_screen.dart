import 'dart:async';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/database/unified_repository.dart';
import 'totp_engine.dart';

class VaultScreen extends StatefulWidget {
  const VaultScreen({super.key});

  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _repo = UnifiedRepository.instance;
  List<Map<String, dynamic>> _credentials = [];
  List<Map<String, dynamic>> _totps = [];
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _load();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final creds = await _repo.listAll('vault_credentials', orderBy: 'id DESC');
    final totps = await _repo.listAll('vault_totp', orderBy: 'id DESC');
    if (!mounted) return;
    setState(() {
      _credentials = creds;
      _totps = totps;
    });
  }

  Future<void> _addCredentialDialog() async {
    final titleCtrl = TextEditingController();
    final userCtrl = TextEditingController();
    final secretCtrl = TextEditingController();
    final urlCtrl = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Vault Credential'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title')),
              TextField(controller: userCtrl, decoration: const InputDecoration(labelText: 'Username / Email')),
              TextField(controller: secretCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Password / Secret')),
              TextField(controller: urlCtrl, decoration: const InputDecoration(labelText: 'URL (optional)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );

    if (saved == true && titleCtrl.text.trim().isNotEmpty) {
      final now = DateTime.now().toIso8601String();
      await _repo.insertRow('vault_credentials', {
        'title': titleCtrl.text.trim(),
        'username': userCtrl.text.trim(),
        'secret': secretCtrl.text,
        'url': urlCtrl.text.trim(),
        'category': 'General',
        'created_at': now,
        'updated_at': now,
      });
      await _load();
    }
  }

  Future<void> _addTotpDialog() async {
    final issuerCtrl = TextEditingController();
    final accountCtrl = TextEditingController();
    final secretCtrl = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add 2FAuth TOTP'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: issuerCtrl, decoration: const InputDecoration(labelText: 'Issuer (e.g. GitHub)')),
              TextField(controller: accountCtrl, decoration: const InputDecoration(labelText: 'Account')),
              TextField(controller: secretCtrl, decoration: const InputDecoration(labelText: 'Base32 Secret')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );

    if (saved == true && secretCtrl.text.trim().isNotEmpty) {
      await _repo.insertRow('vault_totp', {
        'issuer': issuerCtrl.text.trim().isEmpty ? 'Service' : issuerCtrl.text.trim(),
        'account': accountCtrl.text.trim(),
        'secret_base32': secretCtrl.text.trim(),
        'digits': 6,
        'period': 30,
        'algorithm': 'SHA1',
        'created_at': DateTime.now().toIso8601String(),
      });
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Identity & Vaults'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(icon: Icon(Icons.password), text: 'Passwords'),
            Tab(icon: Icon(Icons.phonelink_lock), text: '2FAuth TOTP'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _tabs.index == 0 ? _addCredentialDialog() : _addTotpDialog(),
        child: const Icon(Icons.add),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _credentials.isEmpty
              ? const Center(child: Text('No saved credentials in unified DB.'))
              : ListView.builder(
                  itemCount: _credentials.length,
                  itemBuilder: (_, i) {
                    final item = _credentials[i];
                    return ListTile(
                      leading: const Icon(Icons.key),
                      title: Text(item['title'] as String),
                      subtitle: Text(item['username'] as String),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.copy),
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: item['secret'] as String));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Secret copied to clipboard')),
                              );
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              await _repo.deleteById('vault_credentials', item['id']);
                              await _load();
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
          _totps.isEmpty
              ? const Center(child: Text('No 2FAuth TOTP tokens yet.'))
              : ListView.builder(
                  itemCount: _totps.length,
                  itemBuilder: (_, i) {
                    final item = _totps[i];
                    final period = (item['period'] as int?) ?? 30;
                    final code = TotpEngine.generateCode(
                      secretBase32: item['secret_base32'] as String,
                      digits: (item['digits'] as int?) ?? 6,
                      period: period,
                      algorithm: (item['algorithm'] as String?) ?? 'SHA1',
                    );
                    final rem = TotpEngine.remainingSeconds(period: period);
                    return ListTile(
                      leading: CircleAvatar(child: Text('${rem}s')),
                      title: Text('${item['issuer']} (${item['account']})'),
                      subtitle: Text(code, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, letterSpacing: 2)),
                      trailing: IconButton(
                        icon: const Icon(Icons.copy),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: code));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('TOTP code copied')),
                          );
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
