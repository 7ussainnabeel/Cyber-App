import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/database/unified_repository.dart';
import 'kdbx_decryptor.dart';
import 'totp_engine.dart';

class VaultScreen extends StatefulWidget {
  const VaultScreen({super.key});

  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> {
  final _repo = UnifiedRepository.instance;
  String _section = 'passwords';
  List<Map<String, dynamic>> _credentials = [];
  List<Map<String, dynamic>> _totps = [];
  List<Map<String, dynamic>> _kdbxDbs = [];
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _load();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _section == 'totp') setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final creds = await _repo.listAll('vault_credentials', orderBy: 'id DESC');
    final totps = await _repo.listAll('vault_totp', orderBy: 'id DESC');
    final dbs = await _repo.listAll('kdbx_databases', orderBy: 'id DESC');
    if (!mounted) return;
    setState(() {
      _credentials = creds;
      _totps = totps;
      _kdbxDbs = dbs;
    });
  }

  Future<void> _uploadKeepassDialog() async {
    const fileChannel = MethodChannel('com.unified.platform/files');
    final pathCtrl = TextEditingController();
    final contentCtrl = TextEditingController();
    String mode = 'browse';
    String? pickedName;
    List<int>? pickedBytes;
    String? pickerStatus;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Upload KeePass DB (.kdbx / .xml / .csv)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'browse', label: Text('Device File')),
                    ButtonSegment(value: 'paste', label: Text('Paste XML/CSV')),
                  ],
                  selected: {mode},
                  onSelectionChanged: (s) => setDlgState(() => mode = s.first),
                ),
                const SizedBox(height: 12),
                if (mode == 'browse') ...[
                  FilledButton.icon(
                    onPressed: () async {
                      try {
                        final res = await fileChannel.invokeMapMethod<String, dynamic>('pickFile');
                        if (res != null && res['bytes'] != null) {
                          final raw = res['bytes'];
                          final bytes = raw is Uint8List ? raw.toList() : (raw as List).cast<int>();
                          setDlgState(() {
                            pickedName = res['name']?.toString() ?? 'vault.kdbx';
                            pickedBytes = bytes;
                            pickerStatus = 'Loaded $pickedName (${bytes.length} bytes)';
                          });
                        } else {
                          setDlgState(() => pickerStatus = 'No file selected.');
                        }
                      } catch (e) {
                        setDlgState(() => pickerStatus = 'Picker error: $e');
                      }
                    },
                    icon: const Icon(Icons.folder_open),
                    label: Text(pickedName == null ? 'Browse .kdbx / .xml / .csv' : 'Selected: $pickedName'),
                  ),
                  if (pickerStatus != null) ...[
                    const SizedBox(height: 6),
                    Text(pickerStatus!, style: const TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8))),
                  ],
                  const SizedBox(height: 8),
                  TextField(
                    controller: pathCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Or enter file path manually',
                      hintText: '/path/to/vault.kdbx',
                      isDense: true,
                    ),
                  ),
                ] else
                  TextField(
                    controller: contentCtrl,
                    maxLines: 6,
                    decoration: const InputDecoration(
                      labelText: 'KeePass XML or CSV export',
                      hintText: 'Title,Username,Password,URL\nGitHub,user,pass,https://github.com',
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Import')),
          ],
        ),
      ),
    );

    if (ok != true) return;

    try {
      String filename = 'imported-keepass';
      List<int> rawBytes = [];
      String textContent = '';

      if (mode == 'browse') {
        if (pickedBytes != null) {
          filename = pickedName ?? 'vault.kdbx';
          rawBytes = pickedBytes!;
          if (!filename.toLowerCase().endsWith('.kdbx')) {
            textContent = utf8.decode(rawBytes, allowMalformed: true);
          }
        } else {
          final filePath = pathCtrl.text.trim();
          if (filePath.isEmpty) return;
          final file = File(filePath);
          if (!await file.exists()) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('File not found: $filePath')));
            }
            return;
          }
          filename = file.uri.pathSegments.isNotEmpty ? file.uri.pathSegments.last : filePath;
          rawBytes = await file.readAsBytes();
          if (!filename.toLowerCase().endsWith('.kdbx')) {
            textContent = utf8.decode(rawBytes, allowMalformed: true);
          }
        }
      } else {
        textContent = contentCtrl.text.trim();
        if (textContent.isEmpty) return;
        rawBytes = utf8.encode(textContent);
        filename = textContent.startsWith('<') ? 'pasted-keepass.xml' : 'pasted-keepass.csv';
      }

      final digest = sha256.convert(rawBytes).toString();
      final now = DateTime.now().toIso8601String();
      int importedCount = 0;
      String format = 'CSV';
      String versionInfo = 'KeePass Export';

      String? savedPath = mode == 'browse' && pathCtrl.text.trim().isNotEmpty ? pathCtrl.text.trim() : null;

      // Check binary KDBX magic bytes: 03 D9 A2 9A
      if (rawBytes.length >= 12 &&
          rawBytes[0] == 0x03 &&
          rawBytes[1] == 0xD9 &&
          rawBytes[2] == 0xA2 &&
          rawBytes[3] == 0x9A) {
        format = 'KDBX';
        final minor = rawBytes[8] | (rawBytes[9] << 8);
        final major = rawBytes[10] | (rawBytes[11] << 8);
        versionInfo = 'KDBX v$major.$minor (Encrypted Binary)';
        if (savedPath == null) {
          final localCopy = File('${Directory.systemTemp.path}/kdbx_${digest.substring(0, 12)}.kdbx');
          await localCopy.writeAsBytes(rawBytes, flush: true);
          savedPath = localCopy.path;
        }
      } else if (textContent.contains('<KeePassFile>') || textContent.contains('<Entry>')) {
        format = 'KeePass XML';
        versionInfo = 'KeePass 2.x XML';
        final entries = KdbxDecryptor.parseXmlEntries(textContent);
        for (final e in entries) {
          await _repo.insertRow('vault_credentials', {
            'title': e.title,
            'username': e.username,
            'secret': e.password,
            'url': e.url,
            'notes': e.notes,
            'category': 'KeePassXC',
            'created_at': now,
            'updated_at': now,
          });
          importedCount++;
        }
      } else {
        // CSV import: Title,Username,Password,URL
        final lines = const LineSplitter().convert(textContent).where((l) => l.trim().isNotEmpty).toList();
        for (var i = 0; i < lines.length; i++) {
          final cols = lines[i].split(',').map((c) => c.trim().replaceAll('"', '')).toList();
          if (i == 0 && cols.isNotEmpty && cols[0].toLowerCase() == 'title') continue;
          if (cols.length >= 2) {
            await _repo.insertRow('vault_credentials', {
              'title': cols[0].isEmpty ? 'KeePass Entry' : cols[0],
              'username': cols[1],
              'secret': cols.length > 2 ? cols[2] : '',
              'url': cols.length > 3 ? cols[3] : '',
              'category': 'KeePassXC',
              'created_at': now,
              'updated_at': now,
            });
            importedCount++;
          }
        }
      }

      final dbRowId = await _repo.insertRow('kdbx_databases', {
        'filename': filename,
        'format': format,
        'version_info': versionInfo,
        'entry_count': importedCount,
        'size_bytes': rawBytes.length,
        'sha256_hash': digest,
        'file_path': savedPath,
        'imported_at': now,
      });

      await _load();
      if (format == 'KDBX' && mounted) {
        await _unlockKdbxDialog(
          filename: filename,
          bytes: Uint8List.fromList(rawBytes),
          dbRowId: dbRowId,
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Imported $filename ($format • $importedCount entries)')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('KeePass import failed: $e')));
      }
    }
  }

  Future<void> _unlockKdbxDialog({
    required String filename,
    required Uint8List bytes,
    int? dbRowId,
  }) async {
    final passCtrl = TextEditingController();
    bool obscure = true;
    String? errorMsg;
    bool unlocking = false;

    final unlockedEntries = await showDialog<List<KdbxEntry>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text('Unlock $filename'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Enter Master Password to decrypt KeePass entries:', style: TextStyle(fontSize: 12.5)),
              const SizedBox(height: 10),
              TextField(
                controller: passCtrl,
                obscureText: obscure,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Master Password',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(obscure ? Icons.visibility : Icons.visibility_off),
                    onPressed: () => setDlgState(() => obscure = !obscure),
                  ),
                ),
              ),
              if (errorMsg != null) ...[
                const SizedBox(height: 8),
                Text(errorMsg!, style: const TextStyle(color: Color(0xFFFF4D5A), fontSize: 12)),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, null), child: const Text('Cancel')),
            FilledButton(
              onPressed: unlocking
                  ? null
                  : () {
                      setDlgState(() {
                        unlocking = true;
                        errorMsg = null;
                      });
                      try {
                        final entries = KdbxDecryptor.decryptKdbx(bytes, passCtrl.text);
                        Navigator.pop(ctx, entries);
                      } catch (e) {
                        setDlgState(() {
                          unlocking = false;
                          errorMsg = e.toString().replaceFirst('FormatException: ', '');
                        });
                      }
                    },
              child: Text(unlocking ? 'Decrypting...' : 'Unlock'),
            ),
          ],
        ),
      ),
    );
    passCtrl.dispose();

    if (unlockedEntries != null) {
      final now = DateTime.now().toIso8601String();
      for (final e in unlockedEntries) {
        await _repo.insertRow('vault_credentials', {
          'title': e.title,
          'username': e.username,
          'secret': e.password,
          'url': e.url,
          'notes': e.notes,
          'category': 'KeePass ($filename)',
          'created_at': now,
          'updated_at': now,
        });
      }
      if (dbRowId != null) {
        await _repo.updateRow('kdbx_databases', {'entry_count': unlockedEntries.length}, 'id = ?', [dbRowId]);
      }
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unlocked $filename • ${unlockedEntries.length} entries loaded')),
        );
      }
    }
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
        title: const Text('Vault & 2FAuth'),
        actions: [
          IconButton(
            icon: const Icon(Icons.upload_file),
            tooltip: 'Upload KeePass DB',
            onPressed: _uploadKeepassDialog,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _section == 'passwords' ? _addCredentialDialog() : _addTotpDialog(),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'passwords', icon: Icon(Icons.password, size: 16), label: Text('Passwords & KeePass')),
                  ButtonSegment(value: 'totp', icon: Icon(Icons.phonelink_lock, size: 16), label: Text('2FAuth TOTP')),
                ],
                selected: {_section},
                onSelectionChanged: (s) => setState(() => _section = s.first),
              ),
            ),
          ),
          Expanded(
            child: _section == 'passwords'
                ? ListView(
                    padding: const EdgeInsets.all(14),
                    children: [
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.upload_file, color: Color(0xFF00E5C3)),
                          title: const Text('Upload KeePass DB (.kdbx / .xml / .csv)', style: TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text('${_kdbxDbs.length} DB(s) • ${_credentials.length} credentials'),
                          trailing: FilledButton(onPressed: _uploadKeepassDialog, child: const Text('Upload')),
                        ),
                      ),
                      if (_kdbxDbs.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        ..._kdbxDbs.map((db) => Card(
                              child: ListTile(
                                dense: true,
                                leading: const Icon(Icons.lock_open, color: Color(0xFF0EA5E9)),
                                title: Text('${db['filename']} (${db['format']})'),
                                subtitle: Text('${db['version_info']} • ${db['entry_count']} entries • Tap to unlock'),
                                onTap: () async {
                                  final p = db['file_path'] as String?;
                                  if (p == null || !await File(p).exists()) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(content: Text('Original .kdbx file not found; please re-upload.')),
                                      );
                                    }
                                    return;
                                  }
                                  final bytes = await File(p).readAsBytes();
                                  if (context.mounted) {
                                    await _unlockKdbxDialog(
                                      filename: db['filename'] as String,
                                      bytes: bytes,
                                      dbRowId: db['id'] as int?,
                                    );
                                  }
                                },
                                trailing: IconButton(
                                  icon: const Icon(Icons.delete_outline, size: 18),
                                  onPressed: () async {
                                    await _repo.deleteById('kdbx_databases', db['id']);
                                    await _load();
                                  },
                                ),
                              ),
                            )),
                      ],
                      const SizedBox(height: 6),
                      if (_credentials.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(child: Text('No saved credentials in unified DB.')),
                        )
                      else
                        ..._credentials.map((item) => Card(
                              child: ListTile(
                                leading: const Icon(Icons.key),
                                title: Text(item['title'] as String),
                                subtitle: Text('${item['username']} • ${item['category'] ?? 'General'}'),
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
                              ),
                            )),
                    ],
                  )
                : (_totps.isEmpty
                    ? const Center(child: Text('No 2FAuth TOTP tokens yet.'))
                    : ListView.builder(
                        padding: const EdgeInsets.all(14),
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
                          return Card(
                            child: ListTile(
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
                            ),
                          );
                        },
                      )),
          ),
        ],
      ),
    );
  }
}
