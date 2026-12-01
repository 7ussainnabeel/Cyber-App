import 'dart:io';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../../core/database/unified_repository.dart';

class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _repo = UnifiedRepository.instance;
  final _hostCtrl = TextEditingController(text: 'example.com');
  final _portCtrl = TextEditingController(text: '443');
  String _diagOutput = '';
  bool _runningDiag = false;
  List<Map<String, dynamic>> _findings = [];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _tabs.addListener(() {
      if (mounted) setState(() {});
    });
    _loadFindings();
  }

  @override
  void dispose() {
    _hostCtrl.dispose();
    _portCtrl.dispose();
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _loadFindings() async {
    final rows = await _repo.listAll('security_findings', orderBy: 'id DESC');
    if (mounted) setState(() => _findings = rows);
  }

  /// Real local DNS, TCP port check, and TLS certificate inspection.
  Future<void> _runAuthorizedCheck() async {
    final host = _hostCtrl.text.trim();
    final port = int.tryParse(_portCtrl.text.trim()) ?? 443;
    if (host.isEmpty) return;

    setState(() {
      _runningDiag = true;
      _diagOutput = 'Running authorized DNS/TCP/TLS check for $host:$port...';
    });

    final buf = StringBuffer();
    try {
      final addrs = await InternetAddress.lookup(host);
      buf.writeln('DNS A/AAAA: ${addrs.map((a) => a.address).join(', ')}');

      final sw = Stopwatch()..start();
      if (port == 443 || port == 8443) {
        final sock = await SecureSocket.connect(host, port, timeout: const Duration(seconds: 6));
        sw.stop();
        final cert = sock.peerCertificate;
        buf.writeln('TLS Connected in ${sw.elapsedMilliseconds} ms');
        if (cert != null) {
          buf.writeln('Subject : ${cert.subject}');
          buf.writeln('Issuer  : ${cert.issuer}');
          buf.writeln('Valid   : ${cert.startValidity} -> ${cert.endValidity}');
        }
        await sock.close();
      } else {
        final sock = await Socket.connect(host, port, timeout: const Duration(seconds: 6));
        sw.stop();
        buf.writeln('TCP Port $port OPEN (${sw.elapsedMilliseconds} ms)');
        await sock.close();
      }
    } catch (e) {
      buf.writeln('Check result: $e');
    }

    if (mounted) {
      setState(() {
        _diagOutput = buf.toString();
        _runningDiag = false;
      });
    }
  }

  Future<void> _addFindingDialog() async {
    final titleCtrl = TextEditingController();
    final targetCtrl = TextEditingController();
    String source = 'Nmap';
    String severity = 'medium';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log Security / MobSF Finding'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: source,
                items: const ['Wazuh', 'Suricata', 'Zeek', 'Nmap', 'Greenbone', 'OWASP ZAP', 'Nuclei', 'Trivy', 'Gitleaks', 'MobSF', 'TheHive']
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (v) => source = v ?? source,
                decoration: const InputDecoration(labelText: 'Source Engine'),
              ),
              DropdownButtonFormField<String>(
                initialValue: severity,
                items: const ['critical', 'high', 'medium', 'low', 'info']
                    .map((s) => DropdownMenuItem(value: s, child: Text(s.toUpperCase())))
                    .toList(),
                onChanged: (v) => severity = v ?? severity,
                decoration: const InputDecoration(labelText: 'Severity'),
              ),
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title')),
              TextField(controller: targetCtrl, decoration: const InputDecoration(labelText: 'Target / Asset / APK')),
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
      await _repo.insertRow('security_findings', {
        'source': source,
        'severity': severity,
        'title': titleCtrl.text.trim(),
        'target': targetCtrl.text.trim(),
        'status': 'open',
        'detected_at': DateTime.now().toIso8601String(),
      });
      await _loadFindings();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cybersecurity & MobSF'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(icon: Icon(Icons.shield), text: 'Findings'),
            Tab(icon: Icon(Icons.radar), text: 'Authorized Probe'),
          ],
        ),
      ),
      floatingActionButton: _tabs.index == 0
          ? FloatingActionButton(onPressed: _addFindingDialog, child: const Icon(Icons.add))
          : null,
      body: TabBarView(
        controller: _tabs,
        children: [
          _findings.isEmpty
              ? const Center(child: Text('No security findings logged in unified DB.'))
              : ListView.builder(
                  itemCount: _findings.length,
                  itemBuilder: (_, i) {
                    final f = _findings[i];
                    return ListTile(
                      leading: Chip(label: Text((f['severity'] as String).toUpperCase())),
                      title: Text(f['title'] as String),
                      subtitle: Text('${f['source']} • ${f['target']} • ${f['status']}'),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          await _repo.deleteById('security_findings', f['id']);
                          await _loadFindings();
                        },
                      ),
                    );
                  },
                ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: ListView(
              children: [
                const Text('Authorized DNS / TCP / TLS Certificate Inspector', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(controller: _hostCtrl, decoration: const InputDecoration(labelText: 'Host', border: OutlineInputBorder())),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(controller: _portCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Port', border: OutlineInputBorder())),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _runningDiag ? null : _runAuthorizedCheck,
                  icon: const Icon(Icons.network_check),
                  label: Text(_runningDiag ? 'Checking...' : 'Run Check'),
                ),
                const SizedBox(height: 16),
                SelectableText(_diagOutput, style: const TextStyle(fontFamily: 'monospace')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
