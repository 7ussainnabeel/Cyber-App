import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ItToolsScreen extends StatefulWidget {
  const ItToolsScreen({super.key});

  @override
  State<ItToolsScreen> createState() => _ItToolsScreenState();
}

class _ItToolsScreenState extends State<ItToolsScreen> {
  final _inputCtrl = TextEditingController();
  String _selectedTool = 'Base64 Encode';
  String _output = '';

  @override
  void dispose() {
    _inputCtrl.dispose();
    super.dispose();
  }

  static const _tools = [
    'Base64 Encode',
    'Base64 Decode',
    'SHA-256 Hash',
    'MD5 Hash',
    'JSON Format',
    'JWT Decode',
    'URL Encode',
    'URL Decode',
    'UUID v4 Generate',
    'Password Generate (20 chars)',
    'IPv4 CIDR Info',
  ];

  void _runTool() {
    final input = _inputCtrl.text;
    try {
      String res;
      switch (_selectedTool) {
        case 'Base64 Encode':
          res = base64Encode(utf8.encode(input));
          break;
        case 'Base64 Decode':
          res = utf8.decode(base64Decode(input.trim()));
          break;
        case 'SHA-256 Hash':
          res = sha256.convert(utf8.encode(input)).toString();
          break;
        case 'MD5 Hash':
          res = md5.convert(utf8.encode(input)).toString();
          break;
        case 'JSON Format':
          final decoded = jsonDecode(input);
          res = const JsonEncoder.withIndent('  ').convert(decoded);
          break;
        case 'JWT Decode':
          final parts = input.trim().split('.');
          if (parts.length < 2) {
            throw const FormatException('Invalid JWT format');
          }
          String decodePart(String p) =>
              utf8.decode(base64Url.decode(base64Url.normalize(p)));
          res = 'HEADER:\n${decodePart(parts[0])}\n\nPAYLOAD:\n${decodePart(parts[1])}';
          break;
        case 'URL Encode':
          res = Uri.encodeComponent(input);
          break;
        case 'URL Decode':
          res = Uri.decodeComponent(input);
          break;
        case 'UUID v4 Generate':
          final rng = Random.secure();
          final b = List<int>.generate(16, (_) => rng.nextInt(256));
          b[6] = (b[6] & 0x0f) | 0x40;
          b[8] = (b[8] & 0x3f) | 0x80;
          String hex(int v) => v.toRadixString(16).padLeft(2, '0');
          res = '${b.sublist(0, 4).map(hex).join()}-${b.sublist(4, 6).map(hex).join()}-'
              '${b.sublist(6, 8).map(hex).join()}-${b.sublist(8, 10).map(hex).join()}-'
              '${b.sublist(10, 16).map(hex).join()}';
          break;
        case 'Password Generate (20 chars)':
          const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@#%^&*()-_=+';
          final rng = Random.secure();
          res = List.generate(20, (_) => chars[rng.nextInt(chars.length)]).join();
          break;
        case 'IPv4 CIDR Info':
          res = _calcCidr(input.trim());
          break;
        default:
          res = '';
      }
      setState(() => _output = res);
    } catch (e) {
      setState(() => _output = 'Error: $e');
    }
  }

  String _calcCidr(String cidr) {
    final parts = cidr.split('/');
    if (parts.length != 2) throw const FormatException('Use format A.B.C.D/prefix');
    final octets = parts[0].split('.').map(int.parse).toList();
    final prefix = int.parse(parts[1]);
    if (octets.length != 4 || octets.any((o) => o < 0 || o > 255) || prefix < 0 || prefix > 32) {
      throw const FormatException('Invalid IPv4 CIDR');
    }
    final ip = (octets[0] << 24) | (octets[1] << 16) | (octets[2] << 8) | octets[3];
    final mask = prefix == 0 ? 0 : (0xFFFFFFFF << (32 - prefix)) & 0xFFFFFFFF;
    final network = ip & mask;
    final broadcast = network | (~mask & 0xFFFFFFFF);
    String fmt(int v) => '${(v >> 24) & 0xFF}.${(v >> 16) & 0xFF}.${(v >> 8) & 0xFF}.${v & 0xFF}';
    final total = 1 << (32 - prefix);
    final usable = prefix >= 31 ? total : total - 2;
    return 'Network:   ${fmt(network)}\n'
        'Netmask:   ${fmt(mask)}\n'
        'Broadcast: ${fmt(broadcast)}\n'
        'Total IPs: $total\n'
        'Usable:    $usable';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('IT-Tools (Offline Utilities)')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            DropdownButtonFormField<String>(
              initialValue: _selectedTool,
              decoration: const InputDecoration(labelText: 'Utility', border: OutlineInputBorder()),
              items: _tools.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
              onChanged: (v) {
                if (v != null) setState(() => _selectedTool = v);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _inputCtrl,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Input (e.g. text, JSON, JWT, or 192.168.1.0/24)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _runTool,
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Run'),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  icon: const Icon(Icons.copy),
                  onPressed: _output.isEmpty
                      ? null
                      : () {
                          Clipboard.setData(ClipboardData(text: _output));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Output copied')),
                          );
                        },
                ),
              ],
            ),
            const SizedBox(height: 16),
            SelectableText(
              _output.isEmpty ? 'Output will appear here...' : _output,
              style: const TextStyle(fontFamily: 'monospace'),
            ),
          ],
        ),
      ),
    );
  }
}
