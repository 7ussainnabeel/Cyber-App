import 'dart:convert';
import 'dart:io';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/database/unified_repository.dart';

class SecurityScreen extends StatefulWidget {
  final String initialSection;
  const SecurityScreen({super.key, this.initialSection = 'nmap'});

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  late String _section;
  final _repo = UnifiedRepository.instance;
  final _hostCtrl = TextEditingController(text: 'example.com');
  final _portCtrl = TextEditingController(text: '443');
  final _nmapTargetCtrl = TextEditingController(text: '127.0.0.1');
  final _nmapCustomPortsCtrl = TextEditingController(text: '22,80,443,3000,5432,8080');
  final _secretInputCtrl = TextEditingController();
  final _manifestInputCtrl = TextEditingController();
  String _secretOutput = '';
  String _mobsfOutput = '';

  String _diagOutput = '';
  String? _diagTarget;
  bool _runningDiag = false;

  String _nmapProfile = 'quick';
  bool _autoLogNmapFindings = true;
  bool _runningNmap = false;
  String _nmapOutput = '';
  List<Map<String, dynamic>> _nmapOpenPorts = [];

  List<Map<String, dynamic>> _findings = [];
  List<Map<String, dynamic>> _reports = [];

  static const _serviceNames = {
    21: 'ftp',
    22: 'ssh',
    23: 'telnet',
    25: 'smtp',
    53: 'dns',
    80: 'http',
    110: 'pop3',
    143: 'imap',
    443: 'https',
    445: 'smb',
    3000: 'http-alt/node',
    3306: 'mysql',
    3389: 'rdp',
    5432: 'postgresql',
    6379: 'redis',
    8080: 'http-proxy',
    8443: 'https-alt',
    9000: 'app/portainer',
    27017: 'mongodb',
  };

  @override
  void initState() {
    super.initState();
    _section = widget.initialSection;
    _loadData();
  }

  @override
  void dispose() {
    _hostCtrl.dispose();
    _portCtrl.dispose();
    _nmapTargetCtrl.dispose();
    _nmapCustomPortsCtrl.dispose();
    _secretInputCtrl.dispose();
    _manifestInputCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final rows = await _repo.listAll('security_findings', orderBy: 'id DESC');
    final reports = await _repo.listAll('scan_reports', orderBy: 'id DESC');
    if (mounted) {
      setState(() {
        _findings = rows;
        _reports = reports;
      });
    }
  }

  List<int> _resolveNmapPorts() {
    switch (_nmapProfile) {
      case 'web':
        return [80, 443, 3000, 8000, 8080, 8443, 8888, 9000];
      case 'infra':
        return [21, 22, 25, 53, 445, 3306, 3389, 5432, 6379, 27017];
      case 'custom':
        return _nmapCustomPortsCtrl.text
            .split(',')
            .map((s) => int.tryParse(s.trim()))
            .whereType<int>()
            .where((p) => p >= 1 && p <= 65535)
            .toList();
      case 'quick':
      default:
        return [21, 22, 25, 53, 80, 443, 445, 3000, 3306, 3389, 5432, 6379, 8080, 8443, 27017];
    }
  }

  String _sanitizeHost(String raw) {
    var h = raw.trim();
    if (h.startsWith('http://') || h.startsWith('https://')) {
      final u = Uri.tryParse(h);
      if (u != null && u.host.isNotEmpty) return u.host;
    }
    h = h.split('/').first;
    if (h.contains(':')) h = h.split(':').first;
    return h;
  }

  Future<void> _runNmapScan() async {
    final target = _sanitizeHost(_nmapTargetCtrl.text);
    if (target.isEmpty) return;
    final ports = _resolveNmapPorts();
    if (ports.isEmpty) return;

    setState(() {
      _runningNmap = true;
      _nmapOpenPorts = [];
      _nmapOutput = 'Starting Nmap-compatible TCP scan on $target (${ports.length} ports)...';
    });

    final started = DateTime.now();
    final open = <Map<String, dynamic>>[];
    final buf = StringBuffer();
    buf.writeln('NMAP SCAN REPORT — ${started.toIso8601String()}');
    buf.writeln('Target  : $target');
    buf.writeln('Profile : $_nmapProfile (${ports.length} ports)');

    try {
      final addrs = await InternetAddress.lookup(target);
      buf.writeln('Resolved: ${addrs.map((a) => a.address).join(', ')}');
    } catch (e) {
      buf.writeln('DNS     : lookup failed ($e)');
    }
    buf.writeln('----------------------------------------');
    buf.writeln('PORT      STATE   SERVICE         LATENCY');

    await Future.wait(ports.map((port) async {
      final sw = Stopwatch()..start();
      try {
        final sock = await Socket.connect(target, port, timeout: const Duration(milliseconds: 1200));
        sw.stop();
        await sock.close();
        final svc = _serviceNames[port] ?? 'unknown';
        open.add({'port': port, 'service': svc, 'latencyMs': sw.elapsedMilliseconds});
      } catch (_) {
        // Closed or filtered
      }
    }));

    open.sort((a, b) => (a['port'] as int).compareTo(b['port'] as int));
    for (final p in open) {
      final portStr = '${p['port']}/tcp'.padRight(9);
      final svcStr = (p['service'] as String).padRight(15);
      buf.writeln('$portStr open    $svcStr ${p['latencyMs']}ms');
    }
    if (open.isEmpty) {
      buf.writeln('No open TCP ports detected in scanned range.');
    }
    final elapsed = DateTime.now().difference(started).inMilliseconds;
    buf.writeln('----------------------------------------');
    buf.writeln('Summary: ${open.length} open / ${ports.length} scanned in ${elapsed}ms');

    if (_autoLogNmapFindings && open.isNotEmpty) {
      final risky = open.where((p) => [21, 23, 445, 3306, 3389, 5432, 6379, 27017].contains(p['port'])).toList();
      final sev = risky.isNotEmpty ? 'high' : 'info';
      final portList = open.map((p) => '${p['port']}/${p['service']}').join(', ');
      await _repo.insertRow('security_findings', {
        'source': 'Nmap',
        'severity': sev,
        'title': 'Nmap discovered ${open.length} open port(s) on $target',
        'target': target,
        'description': 'Open ports: $portList',
        'status': 'open',
        'detected_at': DateTime.now().toIso8601String(),
      });
    }

    await _loadData();
    if (mounted) {
      setState(() {
        _nmapOpenPorts = open;
        _nmapOutput = buf.toString();
        _runningNmap = false;
      });
    }
  }

  /// Full Authorized Probe: DNS A/AAAA, reverse DNS, TCP/TLS handshake, X.509 cert expiry, & HTTP security headers.
  Future<void> _runAuthorizedCheck() async {
    final host = _sanitizeHost(_hostCtrl.text);
    final port = int.tryParse(_portCtrl.text.trim()) ?? 443;
    if (host.isEmpty) return;

    setState(() {
      _runningDiag = true;
      _diagTarget = '$host:$port';
      _diagOutput = 'Running full authorized probe for $host:$port...';
    });

    final now = DateTime.now();
    final buf = StringBuffer();
    buf.writeln('========================================');
    buf.writeln('AUTHORIZED SECURITY PROBE REPORT');
    buf.writeln('========================================');
    buf.writeln('Timestamp : ${now.toIso8601String()}');
    buf.writeln('Target    : $host:$port');

    try {
      final addrs = await InternetAddress.lookup(host);
      buf.writeln('DNS A/AAAA: ${addrs.map((a) => a.address).join(', ')}');
      if (addrs.isNotEmpty) {
        try {
          final rev = await addrs.first.reverse();
          buf.writeln('Reverse   : ${rev.host}');
        } catch (_) {
          buf.writeln('Reverse   : (none)');
        }
      }

      final sw = Stopwatch()..start();
      if (port == 443 || port == 8443) {
        final sock = await SecureSocket.connect(host, port, timeout: const Duration(seconds: 6));
        sw.stop();
        final cert = sock.peerCertificate;
        buf.writeln('TCP/TLS   : OPEN & TLS Handshake OK (${sw.elapsedMilliseconds} ms)');
        buf.writeln('Protocol  : ${sock.selectedProtocol ?? 'TLS'}');
        if (cert != null) {
          final daysLeft = cert.endValidity.difference(now).inDays;
          buf.writeln('--- X.509 CERTIFICATE ---');
          buf.writeln('Subject   : ${cert.subject}');
          buf.writeln('Issuer    : ${cert.issuer}');
          buf.writeln('Valid From: ${cert.startValidity.toIso8601String()}');
          buf.writeln('Valid To  : ${cert.endValidity.toIso8601String()} ($daysLeft days remaining)');
        }
        await sock.close();
      } else {
        final sock = await Socket.connect(host, port, timeout: const Duration(seconds: 6));
        sw.stop();
        buf.writeln('TCP State : OPEN (${sw.elapsedMilliseconds} ms)');
        await sock.close();
      }

      // HTTP Security Headers probe on web ports
      if ([80, 443, 8080, 8443].contains(port)) {
        final scheme = (port == 443 || port == 8443) ? 'https' : 'http';
        final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
        try {
          final req = await client.getUrl(Uri.parse('$scheme://$host:$port/'));
          final resp = await req.close();
          await resp.drain<void>();
          buf.writeln('--- HTTP SECURITY HEADERS ---');
          buf.writeln('HTTP Status: ${resp.statusCode}');
          for (final h in [
            'strict-transport-security',
            'content-security-policy',
            'x-frame-options',
            'x-content-type-options',
            'referrer-policy',
            'server',
          ]) {
            final val = resp.headers.value(h);
            buf.writeln('${h.padRight(26)}: ${val ?? 'MISSING'}');
          }
        } catch (e) {
          buf.writeln('HTTP Probe : $e');
        } finally {
          client.close(force: true);
        }
      }
    } catch (e) {
      buf.writeln('Probe Error: $e');
    }

    if (mounted) {
      setState(() {
        _diagOutput = buf.toString();
        _runningDiag = false;
      });
    }
  }

  Future<void> _saveReport(String scanType, String target, String reportText, {String? portsJson}) async {
    if (reportText.trim().isEmpty) return;
    final firstLine = reportText.split('\n').firstWhere((l) => l.trim().isNotEmpty, orElse: () => scanType);
    await _repo.insertRow('scan_reports', {
      'scan_type': scanType,
      'target': target,
      'summary': firstLine,
      'open_ports_json': portsJson,
      'report_text': reportText,
      'created_at': DateTime.now().toIso8601String(),
    });
    await _loadData();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$scanType report saved for $target')));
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
      await _loadData();
    }
  }

  Future<void> _runGitleaksScan() async {
    final text = _secretInputCtrl.text;
    if (text.trim().isEmpty) return;
    final patterns = {
      'AWS Access Key': RegExp(r'AKIA[0-9A-Z]{16}'),
      'GitHub PAT': RegExp(r'ghp_[A-Za-z0-9]{20,}'),
      'Private Key': RegExp(r'-----BEGIN [A-Z ]*PRIVATE KEY-----'),
      'JWT Token': RegExp(r'eyJ[A-Za-z0-9_-]+\.eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+'),
      'Generic Secret/API Key': RegExp(r'''(api_key|secret|password|token)\s*[:=]\s*["'][^"']{6,}["']''', caseSensitive: false),
    };
    final hits = <String>[];
    for (final entry in patterns.entries) {
      if (entry.value.hasMatch(text)) {
        hits.add('• [HIGH] ${entry.key} detected');
      }
    }
    if (hits.isNotEmpty) {
      await _repo.insertRow('security_findings', {
        'source': 'Gitleaks',
        'severity': 'high',
        'title': 'Gitleaks detected ${hits.length} secret pattern(s)',
        'target': 'pasted-source',
        'description': hits.join('\n'),
        'status': 'open',
        'detected_at': DateTime.now().toIso8601String(),
      });
      await _loadData();
    }
    setState(() {
      _secretOutput = hits.isEmpty ? 'Gitleaks: No secrets matched.' : 'Gitleaks Findings:\n${hits.join('\n')}';
    });
  }

  Future<void> _runMobsfAudit() async {
    final xml = _manifestInputCtrl.text;
    if (xml.trim().isEmpty) return;
    final checks = <String>[];
    if (xml.contains('android:debuggable="true"')) checks.add('• [HIGH] android:debuggable="true" enabled');
    if (xml.contains('android:allowBackup="true"')) checks.add('• [MEDIUM] android:allowBackup="true" enabled');
    if (xml.contains('android:usesCleartextTraffic="true"')) checks.add('• [HIGH] Cleartext HTTP traffic permitted');
    if (xml.contains('android:exported="true"')) checks.add('• [INFO] Exported component found (verify intent-filter permissions)');
    if (xml.contains('NSAllowsArbitraryLoads')) checks.add('• [HIGH] iOS ATS NSAllowsArbitraryLoads enabled');
    if (checks.isNotEmpty) {
      await _repo.insertRow('security_findings', {
        'source': 'MobSF',
        'severity': checks.any((c) => c.contains('[HIGH]')) ? 'high' : 'medium',
        'title': 'MobSF manifest audit flagged ${checks.length} issue(s)',
        'target': 'mobile-manifest',
        'description': checks.join('\n'),
        'status': 'open',
        'detected_at': DateTime.now().toIso8601String(),
      });
      await _loadData();
    }
    setState(() {
      _mobsfOutput = checks.isEmpty ? 'MobSF Audit: No insecure manifest flags detected.' : 'MobSF Manifest Findings:\n${checks.join('\n')}';
    });
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (_section) {
      'nmap' => 'Nmap Scanner',
      'probe' => 'Authorized Probe & Reports',
      'gitleaks' => 'Gitleaks & MobSF',
      _ => 'Security Findings',
    };

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      floatingActionButton: _section == 'findings'
          ? FloatingActionButton(onPressed: _addFindingDialog, child: const Icon(Icons.add))
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'nmap', label: Text('Nmap')),
                  ButtonSegment(value: 'probe', label: Text('Probe & Reports')),
                  ButtonSegment(value: 'findings', label: Text('Findings')),
                  ButtonSegment(value: 'gitleaks', label: Text('Gitleaks/MobSF')),
                ],
                selected: {_section},
                onSelectionChanged: (s) => setState(() => _section = s.first),
              ),
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: switch (_section) {
                'findings' => 0,
                'nmap' => 1,
                'probe' => 2,
                _ => 3,
              },
              children: [
          // Tab 1: Findings
          _findings.isEmpty
              ? const Center(child: Text('No security findings logged in unified DB.'))
              : ListView.builder(
                  itemCount: _findings.length,
                  itemBuilder: (_, i) {
                    final f = _findings[i];
                    return ListTile(
                      leading: Chip(label: Text((f['severity'] as String).toUpperCase())),
                      title: Text(f['title'] as String),
                      subtitle: Text('${f['source']} • ${f['target']} • ${f['status']}\n${f['description'] ?? ''}'),
                      isThreeLine: (f['description'] as String?)?.isNotEmpty == true,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.assignment_late_outlined, color: Color(0xFFF59E0B)),
                            tooltip: 'Escalate to TheHive Incident',
                            onPressed: () async {
                              await _repo.insertRow('work_items', {
                                'item_type': 'incident',
                                'title': '[${f['source']}] ${f['title']}',
                                'description': 'Escalated from finding #${f['id']} (${f['target']}): ${f['description'] ?? ''}',
                                'priority': f['severity'] == 'critical' || f['severity'] == 'high' ? 'high' : 'medium',
                                'status': 'open',
                                'assignee': 'SOC Incident Team',
                                'created_at': DateTime.now().toIso8601String(),
                              });
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Escalated to Incident in Tickets & Tasks')),
                                );
                              }
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              await _repo.deleteById('security_findings', f['id']);
                              await _loadData();
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
          // Tab 2: Nmap Scanner
          ListView(
            padding: const EdgeInsets.all(14),
            children: [
              const Text('Authorized Nmap TCP & Service Scanner', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              TextField(
                controller: _nmapTargetCtrl,
                decoration: const InputDecoration(labelText: 'Target Host / IP', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _nmapProfile,
                items: const [
                  DropdownMenuItem(value: 'quick', child: Text('Quick Top 15 Ports')),
                  DropdownMenuItem(value: 'web', child: Text('Web & API Ports (80,443,3000,8080,8443)')),
                  DropdownMenuItem(value: 'infra', child: Text('Database & Infra (22,445,3306,5432,6379)')),
                  DropdownMenuItem(value: 'custom', child: Text('Custom Port List')),
                ],
                onChanged: (v) => setState(() => _nmapProfile = v ?? 'quick'),
                decoration: const InputDecoration(labelText: 'Scan Profile', border: OutlineInputBorder()),
              ),
              if (_nmapProfile == 'custom') ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _nmapCustomPortsCtrl,
                  decoration: const InputDecoration(labelText: 'Ports (comma-separated)', border: OutlineInputBorder()),
                ),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Auto-log open ports to Findings'),
                value: _autoLogNmapFindings,
                onChanged: (v) => setState(() => _autoLogNmapFindings = v),
              ),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _runningNmap ? null : _runNmapScan,
                      icon: const Icon(Icons.play_arrow),
                      label: Text(_runningNmap ? 'Scanning...' : 'Run Nmap Scan'),
                    ),
                  ),
                  if (_nmapOutput.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => _saveReport(
                        'Nmap',
                        _nmapTargetCtrl.text.trim(),
                        _nmapOutput,
                        portsJson: jsonEncode(_nmapOpenPorts),
                      ),
                      icon: const Icon(Icons.save),
                      label: const Text('Save Report'),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              if (_nmapOutput.isNotEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: SelectableText(_nmapOutput, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                  ),
                ),
            ],
          ),
          // Tab 3: Authorized Probe & Saved Reports
          ListView(
            padding: const EdgeInsets.all(14),
            children: [
              const Text('Authorized DNS / TCP / TLS / HTTP Security Probe', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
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
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _runningDiag ? null : _runAuthorizedCheck,
                      icon: const Icon(Icons.network_check),
                      label: Text(_runningDiag ? 'Probing...' : 'Run Full Probe'),
                    ),
                  ),
                  if (_diagOutput.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => _saveReport('Authorized Probe', _diagTarget ?? _hostCtrl.text.trim(), _diagOutput),
                      icon: const Icon(Icons.save),
                      label: const Text('Save'),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      icon: const Icon(Icons.copy),
                      tooltip: 'Copy Report',
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: _diagOutput));
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Report copied')));
                      },
                    ),
                  ],
                ],
              ),
              if (_diagOutput.isNotEmpty) ...[
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: SelectableText(_diagOutput, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Text('SAVED REPORTS (${_reports.length})', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              if (_reports.isEmpty)
                const Text('No saved reports yet. Run a probe or Nmap scan and tap Save.', style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)))
              else
                ..._reports.map((r) => Card(
                      child: ExpansionTile(
                        title: Text('${r['scan_type']} — ${r['target']}'),
                        subtitle: Text(r['created_at'] as String, style: const TextStyle(fontSize: 11)),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18),
                          onPressed: () async {
                            await _repo.deleteById('scan_reports', r['id']);
                            await _loadData();
                          },
                        ),
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: SelectableText(
                              r['report_text'] as String,
                              style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5),
                            ),
                          ),
                        ],
                      ),
                    )),
            ],
          ),
          // Tab 4: Gitleaks Secret Scanner & MobSF Manifest Auditor
          ListView(
            padding: const EdgeInsets.all(14),
            children: [
              const Text('Gitleaks Secret & Credential Scanner', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              TextField(
                controller: _secretInputCtrl,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Paste source code, .env, or config snippet',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(onPressed: _runGitleaksScan, icon: const Icon(Icons.key), label: const Text('Scan for Secrets')),
              if (_secretOutput.isNotEmpty) ...[
                const SizedBox(height: 8),
                SelectableText(_secretOutput, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
              ],
              const Divider(height: 28),
              const Text('MobSF Mobile Manifest / Info.plist Auditor', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              TextField(
                controller: _manifestInputCtrl,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Paste AndroidManifest.xml or Info.plist snippet',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(onPressed: _runMobsfAudit, icon: const Icon(Icons.phonelink_setup), label: const Text('Audit Mobile Manifest')),
              if (_mobsfOutput.isNotEmpty) ...[
                const SizedBox(height: 8),
                SelectableText(_mobsfOutput, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
              ],
            ],
          ),
        ],
            ),
          ),
        ],
      ),
    );
  }
}
