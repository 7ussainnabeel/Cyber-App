import 'dart:convert';
import 'dart:io';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../../core/database/unified_repository.dart';

class ApiStudioScreen extends StatefulWidget {
  const ApiStudioScreen({super.key});

  @override
  State<ApiStudioScreen> createState() => _ApiStudioScreenState();
}

class _ApiStudioScreenState extends State<ApiStudioScreen> {
  final _repo = UnifiedRepository.instance;
  final _urlCtrl = TextEditingController(text: 'https://httpbin.org/get');
  final _bodyCtrl = TextEditingController();
  String _method = 'GET';
  String _responseText = '';
  int? _statusCode;
  bool _loading = false;
  List<Map<String, dynamic>> _saved = [];

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSaved() async {
    final rows = await _repo.listAll('api_requests', orderBy: 'id DESC');
    if (mounted) setState(() => _saved = rows);
  }

  Future<void> _sendRequest() async {
    setState(() {
      _loading = true;
      _responseText = '';
      _statusCode = null;
    });
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final uri = Uri.parse(_urlCtrl.text.trim());
      final req = await client.openUrl(_method, uri);
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      if (_method != 'GET' && _method != 'HEAD' && _bodyCtrl.text.isNotEmpty) {
        req.write(_bodyCtrl.text);
      }
      final resp = await req.close();
      final body = await resp.transform(utf8.decoder).join();
      await _repo.insertRow('api_requests', {
        'collection_name': 'History',
        'name': '$_method ${uri.host}${uri.path}',
        'method': _method,
        'url': uri.toString(),
        'headers_json': '{}',
        'body': _bodyCtrl.text,
        'last_status': resp.statusCode,
        'last_response': body.length > 4000 ? body.substring(0, 4000) : body,
        'updated_at': DateTime.now().toIso8601String(),
      });
      await _loadSaved();
      if (mounted) {
        setState(() {
          _statusCode = resp.statusCode;
          _responseText = body;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _responseText = 'Request failed: $e');
    } finally {
      client.close(force: true);
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('API Studio')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            Row(
              children: [
                DropdownButton<String>(
                  value: _method,
                  items: const ['GET', 'POST', 'PUT', 'PATCH', 'DELETE']
                      .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _method = v);
                  },
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _urlCtrl,
                    decoration: const InputDecoration(labelText: 'Endpoint URL', border: OutlineInputBorder()),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_method != 'GET')
              TextField(
                controller: _bodyCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'JSON Body', border: OutlineInputBorder()),
              ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _loading ? null : _sendRequest,
              icon: const Icon(Icons.send),
              label: Text(_loading ? 'Sending...' : 'Send Request'),
            ),
            if (_statusCode != null) ...[
              const SizedBox(height: 12),
              Text('Status: $_statusCode', style: const TextStyle(fontWeight: FontWeight.bold)),
            ],
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade700),
                borderRadius: BorderRadius.circular(8),
              ),
              child: SelectableText(
                _responseText.isEmpty ? 'Response body will appear here.' : _responseText,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
            const Divider(height: 32),
            const Text('Saved / Recent Requests (Unified DB)', style: TextStyle(fontWeight: FontWeight.bold)),
            ..._saved.take(10).map((r) => ListTile(
                  dense: true,
                  title: Text('${r['method']} ${r['url']}'),
                  subtitle: Text('HTTP ${r['last_status'] ?? '-'}'),
                  onTap: () {
                    setState(() {
                      _method = r['method'] as String;
                      _urlCtrl.text = r['url'] as String;
                      _bodyCtrl.text = (r['body'] as String?) ?? '';
                      _responseText = (r['last_response'] as String?) ?? '';
                      _statusCode = r['last_status'] as int?;
                    });
                  },
                )),
          ],
        ),
      ),
    );
  }
}
