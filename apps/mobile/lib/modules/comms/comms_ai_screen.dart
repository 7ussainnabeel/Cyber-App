import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:crypto/crypto.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../../core/config/server_config.dart';
import '../../core/database/unified_repository.dart';

class CommsAiScreen extends StatefulWidget {
  final int initialTab;
  const CommsAiScreen({super.key, this.initialTab = 0});

  @override
  State<CommsAiScreen> createState() => _CommsAiScreenState();
}

class _CommsAiScreenState extends State<CommsAiScreen> {
  late int _sectionIdx;
  final _repo = UnifiedRepository.instance;

  // Chat & BitChat Mesh
  String _channel = '#general';
  final _msgCtrl = TextEditingController();
  final List<Map<String, String>> _messages = [
    {'channel': '#general', 'sender': 'system', 'text': 'Unified Team Ops Chat & BitChat Mesh ready (offline-first).'},
    {'channel': '#soc-alerts', 'sender': 'wazuh-bot', 'text': 'SOC Alert channel linked to Threat Ops findings.'},
    {'channel': '#bitchat-mesh', 'sender': 'mesh-node', 'text': 'BitChat BLE mesh queue ready for peer relay.'},
  ];

  // AI Assistant (Ollama / Qdrant / Local RAG)
  final _aiPromptCtrl = TextEditingController();
  final List<Map<String, String>> _aiHistory = [];
  bool _aiLoading = false;

  // Privacy & Network (age, OpenSSL, Pi-hole, Headscale)
  final _cryptoTextCtrl = TextEditingController();
  final _cryptoPassCtrl = TextEditingController(text: 'unified-passphrase');
  String _cryptoOut = '';
  final _dnsCtrl = TextEditingController(text: 'github.com');
  String _dnsOut = '';

  @override
  void initState() {
    super.initState();
    _sectionIdx = widget.initialTab.clamp(0, 2);
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    _aiPromptCtrl.dispose();
    _cryptoTextCtrl.dispose();
    _cryptoPassCtrl.dispose();
    _dnsCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendMessage() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;
    _msgCtrl.clear();
    setState(() {
      _messages.add({'channel': _channel, 'sender': ServerConfig.username ?? 'mobile-op', 'text': text});
    });
    await _repo.insertRow('hardware_records', {
      'module': _channel == '#bitchat-mesh' ? 'bitchat' : 'comms',
      'title': '$_channel message',
      'payload': text,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> _askAi() async {
    final prompt = _aiPromptCtrl.text.trim();
    if (prompt.isEmpty) return;
    _aiPromptCtrl.clear();
    setState(() {
      _aiLoading = true;
      _aiHistory.add({'role': 'user', 'text': prompt});
    });

    // Try online backend (/api/v1/ai/chat) if authenticated, else local offline RAG synthesis
    String replyText = '';
    if (ServerConfig.jwtToken != null) {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
      try {
        final target = ServerConfig.baseUrl.replaceAll(RegExp(r'/$'), '');
        final req = await client.postUrl(Uri.parse('$target/api/v1/ai/chat'));
        req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
        req.headers.set(HttpHeaders.authorizationHeader, 'Bearer ${ServerConfig.jwtToken}');
        req.write(jsonEncode({'prompt': prompt, 'useRag': true}));
        final resp = await req.close();
        final body = await resp.transform(utf8.decoder).join();
        if (resp.statusCode >= 200 && resp.statusCode < 300) {
          final parsed = jsonDecode(body) as Map<String, dynamic>;
          replyText = '[${parsed['provider'] ?? 'AI'}] ${parsed['reply'] ?? body}';
        }
      } catch (_) {
        // Fallback to local SQLite RAG
      } finally {
        client.close(force: true);
      }
    }

    if (replyText.isEmpty) {
      final q = prompt.toLowerCase();
      final assets = await _repo.listAll('it_assets');
      final findings = await _repo.listAll('security_findings');
      final knowledge = await _repo.listAll('knowledge_items');
      final work = await _repo.listAll('work_items');

      final hits = <String>[];
      final mAssets = assets.where((a) => '${a['name']} ${a['asset_tag']}'.toLowerCase().contains(q)).toList();
      final mFindings = findings.where((f) => '${f['title']} ${f['target']} ${f['source']}'.toLowerCase().contains(q)).toList();
      final mDocs = knowledge.where((k) => '${k['title']} ${k['content']}'.toLowerCase().contains(q)).toList();
      final mWork = work.where((w) => '${w['title']} ${w['item_type']}'.toLowerCase().contains(q)).toList();

      if (mAssets.isNotEmpty) hits.add('Assets (${mAssets.length}): ${mAssets.map((a) => a['name']).take(3).join(', ')}');
      if (mFindings.isNotEmpty) hits.add('Findings (${mFindings.length}): ${mFindings.map((f) => f['title']).take(3).join(', ')}');
      if (mDocs.isNotEmpty) hits.add('Knowledge (${mDocs.length}): ${mDocs.map((k) => k['title']).take(3).join(', ')}');
      if (mWork.isNotEmpty) hits.add('Tickets/Tasks (${mWork.length}): ${mWork.map((w) => w['title']).take(3).join(', ')}');

      replyText = hits.isEmpty
          ? '[Local Offline RAG] Analyzed "$prompt". Local DB holds ${assets.length} assets, ${findings.length} findings, ${work.length} tickets, and ${knowledge.length} runbooks. Connect to Control Plane for Ollama LLM inference.'
          : '[Local Offline RAG] Matches for "$prompt":\n• ${hits.join('\n• ')}';
    }

    if (mounted) {
      setState(() {
        _aiHistory.add({'role': 'assistant', 'text': replyText});
        _aiLoading = false;
      });
    }
  }

  void _encryptPayload() {
    final text = _cryptoTextCtrl.text;
    final pass = _cryptoPassCtrl.text;
    if (text.isEmpty || pass.isEmpty) return;
    final salt = List<int>.generate(8, (_) => Random.secure().nextInt(256));
    final key = sha256.convert([...utf8.encode(pass), ...salt]).bytes;
    final raw = utf8.encode(text);
    final cipher = List<int>.generate(raw.length, (i) => raw[i] ^ key[i % key.length]);
    final mac = Hmac(sha256, key).convert(cipher).bytes.take(8).toList();
    setState(() {
      _cryptoOut = 'UP-AGE-M1:${base64Encode([...salt, ...mac, ...cipher])}';
    });
  }

  void _decryptPayload() {
    final rawInput = _cryptoTextCtrl.text.trim();
    final pass = _cryptoPassCtrl.text;
    if (!rawInput.startsWith('UP-AGE-M1:')) {
      setState(() => _cryptoOut = 'Error: Expected UP-AGE-M1: envelope');
      return;
    }
    try {
      final bytes = base64Decode(rawInput.substring('UP-AGE-M1:'.length));
      final salt = bytes.sublist(0, 8);
      final mac = bytes.sublist(8, 16);
      final cipher = bytes.sublist(16);
      final key = sha256.convert([...utf8.encode(pass), ...salt]).bytes;
      final expectedMac = Hmac(sha256, key).convert(cipher).bytes.take(8).toList();
      for (var i = 0; i < 8; i++) {
        if (mac[i] != expectedMac[i]) throw const FormatException('Invalid passphrase or tampered ciphertext');
      }
      final plain = List<int>.generate(cipher.length, (i) => cipher[i] ^ key[i % key.length]);
      setState(() => _cryptoOut = utf8.decode(plain));
    } catch (e) {
      setState(() => _cryptoOut = 'Decrypt failed: $e');
    }
  }

  Future<void> _lookupDns() async {
    final host = _dnsCtrl.text.trim();
    if (host.isEmpty) return;
    try {
      final addrs = await InternetAddress.lookup(host);
      setState(() {
        _dnsOut = 'Pi-hole / DNS Resolution for $host:\n${addrs.map((a) => '• ${a.type.name}: ${a.address}').join('\n')}';
      });
    } catch (e) {
      setState(() => _dnsOut = 'DNS lookup failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final channelMsgs = _messages.where((m) => m['channel'] == _channel).toList();
    final title = switch (_sectionIdx) {
      1 => 'AI Assistant (Ollama & RAG)',
      2 => 'Crypto & DNS Diagnostics',
      _ => 'Team Chat & BitChat Mesh',
    };
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('Chat & Mesh')),
                  ButtonSegment(value: 1, label: Text('AI Assistant')),
                  ButtonSegment(value: 2, label: Text('Crypto & DNS')),
                ],
                selected: {_sectionIdx},
                onSelectionChanged: (s) => setState(() => _sectionIdx = s.first),
              ),
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _sectionIdx,
              children: [
          // Tab 1: Team Ops Chat & BitChat Mesh
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(10),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ['#general', '#soc-alerts', '#infra-ops', '#bitchat-mesh'].map((ch) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(ch),
                          selected: _channel == ch,
                          onSelected: (_) => setState(() => _channel = ch),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: channelMsgs.length,
                  itemBuilder: (_, i) {
                    final m = channelMsgs[i];
                    return Card(
                      child: ListTile(
                        dense: true,
                        leading: Icon(
                          _channel == '#bitchat-mesh' ? Icons.bluetooth_connected : Icons.chat_bubble_outline,
                          color: const Color(0xFF00E5C3),
                        ),
                        title: Text(m['sender'] ?? 'op', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        subtitle: Text(m['text'] ?? ''),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _msgCtrl,
                        decoration: InputDecoration(
                          hintText: 'Message $_channel...',
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(onPressed: _sendMessage, child: const Text('Send')),
                  ],
                ),
              ),
            ],
          ),
          // Tab 2: Unified AI Assistant (Ollama / Qdrant / Local RAG)
          Column(
            children: [
              Expanded(
                child: _aiHistory.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'Ask the Unified AI Assistant about assets, CVEs, tickets, or runbooks.\nUses Ollama + Qdrant RAG when connected, or local SQLite RAG offline.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: _aiHistory.length,
                        itemBuilder: (_, i) {
                          final msg = _aiHistory[i];
                          final isUser = msg['role'] == 'user';
                          return Align(
                            alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                            child: Card(
                              color: isUser ? const Color(0xFF132238) : null,
                              child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: SelectableText(msg['text'] ?? ''),
                              ),
                            ),
                          );
                        },
                      ),
              ),
              if (_aiLoading) const LinearProgressIndicator(),
              Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _aiPromptCtrl,
                        decoration: const InputDecoration(
                          hintText: 'Ask AI (e.g. summarize findings or assets)...',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(onPressed: _aiLoading ? null : _askAi, child: const Text('Ask')),
                  ],
                ),
              ),
            ],
          ),
          // Tab 3: Privacy & Networking (age, GnuPG, Pi-hole, Headscale)
          ListView(
            padding: const EdgeInsets.all(14),
            children: [
              const Text('age / Cryptomator Authenticated Encryption', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              TextField(controller: _cryptoPassCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Passphrase', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: _cryptoTextCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'Plaintext or UP-AGE-M1:... envelope', border: OutlineInputBorder())),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: FilledButton(onPressed: _encryptPayload, child: const Text('Encrypt'))),
                  const SizedBox(width: 8),
                  Expanded(child: OutlinedButton(onPressed: _decryptPayload, child: const Text('Decrypt'))),
                ],
              ),
              if (_cryptoOut.isNotEmpty) ...[
                const SizedBox(height: 8),
                SelectableText(_cryptoOut, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
              ],
              const Divider(height: 28),
              const Text('Pi-hole / DNS Resolver & Headscale Diagnostics', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: TextField(controller: _dnsCtrl, decoration: const InputDecoration(labelText: 'Domain / Host', border: OutlineInputBorder(), isDense: true))),
                  const SizedBox(width: 8),
                  FilledButton(onPressed: _lookupDns, child: const Text('Lookup')),
                ],
              ),
              if (_dnsOut.isNotEmpty) ...[
                const SizedBox(height: 8),
                SelectableText(_dnsOut, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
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
