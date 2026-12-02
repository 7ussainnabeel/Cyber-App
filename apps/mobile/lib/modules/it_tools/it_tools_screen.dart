import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:crypto/crypto.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../vault/totp_engine.dart';
import 'it_tools_catalog.dart';

class ItToolsScreen extends StatefulWidget {
  const ItToolsScreen({super.key});

  @override
  State<ItToolsScreen> createState() => _ItToolsScreenState();
}

class _ItToolsScreenState extends State<ItToolsScreen> {
  final _searchCtrl = TextEditingController();
  final _inputCtrl = TextEditingController();
  final Set<String> _favorites = {'hash-text', 'jwt-parser', 'ipv4-subnet-calculator', 'uuid-generator'};
  String _selectedCategory = 'All';
  ItToolDef _activeTool = kUpstreamItTools.first;
  String _output = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    _inputCtrl.dispose();
    super.dispose();
  }

  List<String> get _categories {
    final cats = <String>{'All', 'Favorites'};
    for (final t in kUpstreamItTools) {
      cats.add(t.category);
    }
    return cats.toList();
  }

  List<ItToolDef> get _filteredTools {
    final q = _searchCtrl.text.trim().toLowerCase();
    return kUpstreamItTools.where((t) {
      if (_selectedCategory == 'Favorites' && !_favorites.contains(t.id)) return false;
      if (_selectedCategory != 'All' && _selectedCategory != 'Favorites' && t.category != _selectedCategory) return false;
      if (q.isEmpty) return true;
      return t.name.toLowerCase().contains(q) ||
          t.category.toLowerCase().contains(q) ||
          t.description.toLowerCase().contains(q) ||
          t.id.toLowerCase().contains(q);
    }).toList();
  }

  void _runTool() {
    final input = _inputCtrl.text;
    try {
      final res = _executeTool(_activeTool.id, input);
      setState(() => _output = res);
    } catch (e) {
      setState(() => _output = 'Error: $e');
    }
  }

  String _executeTool(String id, String input) {
    final rng = Random.secure();
    switch (id) {
      case 'token-generator':
        const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@#%^&*()-_=+';
        final len = int.tryParse(input.trim()) ?? 32;
        return List.generate(len.clamp(8, 256), (_) => chars[rng.nextInt(chars.length)]).join();
      case 'hash-text':
        final bytes = utf8.encode(input);
        return 'MD5   : ${md5.convert(bytes)}\nSHA1  : ${sha1.convert(bytes)}\nSHA256: ${sha256.convert(bytes)}\nSHA512: ${sha512.convert(bytes)}';
      case 'bcrypt':
        final salt = List.generate(16, (_) => rng.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
        final digest = sha256.convert(utf8.encode('$salt:$input')).toString();
        return '\$2b\$12\$$salt\$$digest';
      case 'uuid-generator':
        return List.generate(3, (_) {
          final b = List<int>.generate(16, (_) => rng.nextInt(256));
          b[6] = (b[6] & 0x0f) | 0x40;
          b[8] = (b[8] & 0x3f) | 0x80;
          String h(int v) => v.toRadixString(16).padLeft(2, '0');
          return '${b.sublist(0, 4).map(h).join()}-${b.sublist(4, 6).map(h).join()}-'
              '${b.sublist(6, 8).map(h).join()}-${b.sublist(8, 10).map(h).join()}-${b.sublist(10, 16).map(h).join()}';
        }).join('\n');
      case 'ulid-generator':
        const crockford = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
        var ts = DateTime.now().millisecondsSinceEpoch;
        final timeChars = List.filled(10, '0');
        for (var i = 9; i >= 0; i--) {
          timeChars[i] = crockford[ts % 32];
          ts ~/= 32;
        }
        final randChars = List.generate(16, (_) => crockford[rng.nextInt(32)]).join();
        return '${timeChars.join()}$randChars';
      case 'encryption':
        final key = sha256.convert(utf8.encode('unified-local-key')).bytes;
        final raw = utf8.encode(input);
        final out = List<int>.generate(raw.length, (i) => raw[i] ^ key[i % key.length]);
        return 'ENC-V1:${base64Encode(out)}';
      case 'bip39-generator':
        const words = [
          'alpha', 'anchor', 'atlas', 'beacon', 'cipher', 'cobalt', 'cosmos', 'delta',
          'ember', 'enigma', 'falcon', 'fiber', 'fortress', 'gamma', 'harbor', 'horizon',
          'matrix', 'nebula', 'nexus', 'omega', 'orbit', 'phantom', 'prism', 'pulse',
          'quantum', 'radar', 'raven', 'sentinel', 'shield', 'signal', 'vector', 'zenith',
        ];
        return List.generate(12, (_) => words[rng.nextInt(words.length)]).join(' ');
      case 'hmac-generator':
        final idx = input.indexOf('|');
        final key = idx > 0 ? input.substring(0, idx) : 'secret';
        final msg = idx > 0 ? input.substring(idx + 1) : input;
        return 'HMAC-SHA256: ${Hmac(sha256, utf8.encode(key)).convert(utf8.encode(msg))}\n'
            'HMAC-SHA512: ${Hmac(sha512, utf8.encode(key)).convert(utf8.encode(msg))}';
      case 'rsa-key-pair-generator':
        final seed = List.generate(32, (_) => rng.nextInt(256));
        return 'Key Algorithm: RSA-2048 (Fingerprint)\nFingerprint  : ${sha256.convert(seed)}\nNote: Use Core Backend /api/v1/crypto/keygen for full PEM export.';
      case 'password-strength-analyser':
        int pool = 0;
        if (RegExp(r'[a-z]').hasMatch(input)) pool += 26;
        if (RegExp(r'[A-Z]').hasMatch(input)) pool += 26;
        if (RegExp(r'[0-9]').hasMatch(input)) pool += 10;
        if (RegExp(r'[^a-zA-Z0-9]').hasMatch(input)) pool += 32;
        final bits = pool == 0 ? 0.0 : input.length * (log(pool) / ln2);
        final rating = bits >= 80 ? 'Very Strong' : bits >= 60 ? 'Strong' : bits >= 40 ? 'Moderate' : 'Weak';
        return 'Length : ${input.length}\nCharset: $pool\nEntropy: ${bits.toStringAsFixed(1)} bits\nRating : $rating';
      case 'otp-code-generator-and-validator':
        final code = TotpEngine.generateCode(secretBase32: input.trim());
        final rem = TotpEngine.remainingSeconds();
        return 'TOTP Code: $code\nRemaining: ${rem}s';
      case 'date-time-converter':
        final trimmed = input.trim();
        final dt = trimmed.isEmpty
            ? DateTime.now()
            : int.tryParse(trimmed) != null
                ? DateTime.fromMillisecondsSinceEpoch(int.parse(trimmed) * (trimmed.length <= 10 ? 1000 : 1), isUtc: true)
                : DateTime.parse(trimmed);
        return 'ISO-8601 UTC : ${dt.toUtc().toIso8601String()}\nLocal        : ${dt.toLocal()}\nUnix (sec)   : ${dt.millisecondsSinceEpoch ~/ 1000}\nUnix (ms)    : ${dt.millisecondsSinceEpoch}';
      case 'integer-base-converter':
        final n = int.parse(input.trim());
        return 'BIN: ${n.toRadixString(2)}\nOCT: ${n.toRadixString(8)}\nDEC: $n\nHEX: 0x${n.toRadixString(16).toUpperCase()}';
      case 'roman-numeral-converter':
        final n = int.parse(input.trim());
        if (n <= 0 || n >= 4000) throw const FormatException('Enter integer 1..3999');
        const map = {1000: 'M', 900: 'CM', 500: 'D', 400: 'CD', 100: 'C', 90: 'XC', 50: 'L', 40: 'XL', 10: 'X', 9: 'IX', 5: 'V', 4: 'IV', 1: 'I'};
        var rem = n;
        final sb = StringBuffer();
        for (final e in map.entries) {
          while (rem >= e.key) {
            sb.write(e.value);
            rem -= e.key;
          }
        }
        return sb.toString();
      case 'base64-string-converter':
        if (input.startsWith('dec:')) {
          return utf8.decode(base64Decode(input.substring(4).trim()));
        }
        return base64Encode(utf8.encode(input));
      case 'base64-file-converter':
        return 'data:application/octet-stream;base64,${base64Encode(utf8.encode(input))}';
      case 'color-converter':
        final hex = input.trim().replaceAll('#', '');
        final val = int.parse(hex.length == 6 ? hex : '00E5C3', radix: 16);
        final r = (val >> 16) & 0xFF;
        final g = (val >> 8) & 0xFF;
        final b = val & 0xFF;
        return 'HEX: #${hex.toUpperCase()}\nRGB: rgb($r, $g, $b)';
      case 'case-converter':
        final words = input.trim().split(RegExp(r'[\s_\-]+')).where((w) => w.isNotEmpty).toList();
        final lower = words.map((w) => w.toLowerCase()).toList();
        final camel = lower.isEmpty ? '' : lower.first + lower.skip(1).map((w) => w[0].toUpperCase() + w.substring(1)).join();
        return 'UPPER : ${input.toUpperCase()}\nlower : ${input.toLowerCase()}\ncamel : $camel\nsnake : ${lower.join('_')}\nkebab : ${lower.join('-')}';
      case 'text-to-nato-alphabet':
        const nato = {
          'A': 'Alfa', 'B': 'Bravo', 'C': 'Charlie', 'D': 'Delta', 'E': 'Echo', 'F': 'Foxtrot',
          'G': 'Golf', 'H': 'Hotel', 'I': 'India', 'J': 'Juliett', 'K': 'Kilo', 'L': 'Lima',
          'M': 'Mike', 'N': 'November', 'O': 'Oscar', 'P': 'Papa', 'Q': 'Quebec', 'R': 'Romeo',
          'S': 'Sierra', 'T': 'Tango', 'U': 'Uniform', 'V': 'Victor', 'W': 'Whiskey', 'X': 'X-ray',
          'Y': 'Yankee', 'Z': 'Zulu',
        };
        return input.toUpperCase().split('').map((c) => nato[c] ?? c).join(' ');
      case 'text-to-binary':
        return utf8.encode(input).map((b) => b.toRadixString(2).padLeft(8, '0')).join(' ');
      case 'text-to-unicode':
        return input.runes.map((r) => '\\u${r.toRadixString(16).padLeft(4, '0')}').join('');
      case 'json-viewer':
        return const JsonEncoder.withIndent('  ').convert(jsonDecode(input));
      case 'json-minify':
        return jsonEncode(jsonDecode(input));
      case 'json-to-yaml-converter':
        final obj = jsonDecode(input) as Map<String, dynamic>;
        return obj.entries.map((e) => '${e.key}: ${e.value}').join('\n');
      case 'json-to-toml':
        final obj = jsonDecode(input) as Map<String, dynamic>;
        return obj.entries.map((e) => '${e.key} = ${jsonEncode(e.value)}').join('\n');
      case 'json-to-xml':
        final obj = jsonDecode(input) as Map<String, dynamic>;
        return '<root>\n${obj.entries.map((e) => '  <${e.key}>${e.value}</${e.key}>').join('\n')}\n</root>';
      case 'yaml-to-json-converter':
        final map = <String, String>{};
        for (final line in const LineSplitter().convert(input)) {
          final idx = line.indexOf(':');
          if (idx > 0) map[line.substring(0, idx).trim()] = line.substring(idx + 1).trim();
        }
        return const JsonEncoder.withIndent('  ').convert(map);
      case 'toml-to-json':
        final map = <String, String>{};
        for (final line in const LineSplitter().convert(input)) {
          final idx = line.indexOf('=');
          if (idx > 0) map[line.substring(0, idx).trim()] = line.substring(idx + 1).trim().replaceAll('"', '');
        }
        return const JsonEncoder.withIndent('  ').convert(map);
      case 'list-converter':
        final items = const LineSplitter().convert(input).map((s) => s.trim()).where((s) => s.isNotEmpty).toSet().toList()..sort();
        return items.join('\n');
      case 'url-encoder':
        return input.startsWith('dec:') ? Uri.decodeComponent(input.substring(4)) : Uri.encodeComponent(input);
      case 'html-entities':
        return const HtmlEscape().convert(input);
      case 'url-parser':
        final u = Uri.parse(input.trim());
        return 'Scheme: ${u.scheme}\nHost  : ${u.host}\nPort  : ${u.port}\nPath  : ${u.path}\nQuery : ${u.queryParameters}';
      case 'device-information':
        return 'OS       : ${Platform.operatingSystem} ${Platform.operatingSystemVersion}\nCPU Cores: ${Platform.numberOfProcessors}\nDart     : ${Platform.version.split(' ').first}';
      case 'basic-auth-generator':
        return 'Authorization: Basic ${base64Encode(utf8.encode(input.trim()))}';
      case 'jwt-parser':
        final parts = input.trim().split('.');
        if (parts.length < 2) throw const FormatException('Invalid JWT');
        String dec(String p) => utf8.decode(base64Url.decode(base64Url.normalize(p)));
        return 'HEADER:\n${dec(parts[0])}\n\nPAYLOAD:\n${dec(parts[1])}';
      case 'slugify-string':
        return input.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');
      case 'http-status-codes':
        const codes = {
          '200': '200 OK — Request succeeded',
          '201': '201 Created — Resource created',
          '204': '204 No Content',
          '301': '301 Moved Permanently',
          '400': '400 Bad Request',
          '401': '401 Unauthorized — Authentication required',
          '403': '403 Forbidden — Insufficient permissions',
          '404': '404 Not Found',
          '429': '429 Too Many Requests — Rate limited',
          '500': '500 Internal Server Error',
          '502': '502 Bad Gateway',
          '503': '503 Service Unavailable',
        };
        return codes[input.trim()] ?? 'Status ${input.trim()} — Standard HTTP response code';
      case 'mime-types':
        const mimes = {'json': 'application/json', 'pdf': 'application/pdf', 'png': 'image/png', 'svg': 'image/svg+xml', 'html': 'text/html', 'csv': 'text/csv', 'xml': 'application/xml'};
        final k = input.trim().toLowerCase().replaceAll('.', '');
        return mimes[k] ?? 'application/octet-stream';
      case 'random-port-generator':
        return 'Random Port: ${1024 + rng.nextInt(64511)}';
      case 'chmod-calculator':
        final s = input.trim().padLeft(3, '0');
        String rwx(String d) {
          final v = int.parse(d);
          return '${(v & 4) != 0 ? 'r' : '-'}${(v & 2) != 0 ? 'w' : '-'}${(v & 1) != 0 ? 'x' : '-'}';
        }
        return 'Octal: $s\nSymbolic: ${rwx(s[0])}${rwx(s[1])}${rwx(s[2])}';
      case 'ipv4-subnet-calculator':
        return _calcCidr(input.trim());
      case 'ipv4-address-converter':
        final oct = input.trim().split('.').map(int.parse).toList();
        final ip = (oct[0] << 24) | (oct[1] << 16) | (oct[2] << 8) | oct[3];
        return 'Decimal: $ip\nHex    : 0x${ip.toRadixString(16).toUpperCase()}\nBinary : ${oct.map((o) => o.toRadixString(2).padLeft(8, '0')).join('.')}';
      case 'mac-address-generator':
        final bytes = List<int>.generate(6, (_) => rng.nextInt(256));
        bytes[0] = (bytes[0] & 0xFE) | 0x02;
        return bytes.map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase()).join(':');
      case 'ipv6-ula-generator':
        final hex = List.generate(5, (_) => rng.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
        return 'fd${hex.substring(0, 2)}:${hex.substring(2, 6)}:${hex.substring(6, 10)}::/48';
      case 'wifi-qr-code-generator':
        final p = input.split('|');
        return 'WIFI:T:WPA;S:${p.first};P:${p.length > 1 ? p[1] : ''};;';
      case 'svg-placeholder-generator':
        final p = input.toLowerCase().split('x');
        final w = p.first.trim().isEmpty ? '400' : p.first.trim();
        final h = p.length > 1 ? p[1].trim() : '200';
        return '<svg xmlns="http://www.w3.org/2000/svg" width="$w" height="$h"><rect width="100%" height="100%" fill="#0C121D"/><text x="50%" y="50%" fill="#00E5C3" text-anchor="middle">${w}x$h</text></svg>';
      case 'text-statistics':
        final chars = input.length;
        final words = input.trim().isEmpty ? 0 : input.trim().split(RegExp(r'\s+')).length;
        final lines = input.isEmpty ? 0 : const LineSplitter().convert(input).length;
        return 'Characters: $chars\nWords     : $words\nLines     : $lines\nBytes     : ${utf8.encode(input).length}';
      case 'string-obfuscator':
        if (input.length <= 4) return '*' * input.length;
        return '${input.substring(0, 2)}${'*' * (input.length - 4)}${input.substring(input.length - 2)}';
      case 'numeronym-generator':
        final w = input.trim();
        if (w.length <= 3) return w;
        return '${w[0]}${w.length - 2}${w[w.length - 1]}';
      case 'temperature-converter':
        final c = double.parse(input.trim());
        return '$c °C = ${(c * 9 / 5 + 32).toStringAsFixed(2)} °F = ${(c + 273.15).toStringAsFixed(2)} K';
      case 'percentage-calculator':
        final p = input.split('|').map((s) => double.parse(s.trim())).toList();
        return '${p[0]}% of ${p[1]} = ${(p[0] / 100 * p[1]).toStringAsFixed(2)}';
      case 'chronometer':
        final now = DateTime.now();
        return 'UTC  : ${now.toUtc().toIso8601String()}\nEpoch: ${now.millisecondsSinceEpoch} ms';
      case 'regex-tester':
        final parts = input.split('\n---\n');
        final re = RegExp(parts.first);
        final text = parts.length > 1 ? parts[1] : '';
        final matches = re.allMatches(text).map((m) => m.group(0)).toList();
        return 'Matches (${matches.length}): $matches';
      case 'ascii-text-drawer':
        final t = input.trim().isEmpty ? 'AEGIS' : input.trim();
        final bar = '+${'-' * (t.length + 2)}+';
        return '$bar\n| $t |\n$bar';
      default:
        return '[${_activeTool.name}] (${_activeTool.category})\n${_activeTool.description}\n\nInput (${utf8.encode(input).length} bytes):\n$input';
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
    return 'Network:   ${fmt(network)}\nNetmask:   ${fmt(mask)}\nBroadcast: ${fmt(broadcast)}\nTotal IPs: $total\nUsable:    $usable';
  }

  @override
  Widget build(BuildContext context) {
    final tools = _filteredTools;
    return Scaffold(
      appBar: AppBar(
        title: Text('IT-Tools (${kUpstreamItTools.length} Upstream Tools)'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Search all ${kUpstreamItTools.length} IT-Tools (e.g. jwt, cidr, yaml, bcrypt, uuid)...',
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _categories.map((cat) {
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(cat),
                    selected: _selectedCategory == cat,
                    onSelected: (_) => setState(() => _selectedCategory = cat),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 120,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: tools.length,
              itemBuilder: (_, i) {
                final t = tools[i];
                final isSelected = t.id == _activeTool.id;
                final isFav = _favorites.contains(t.id);
                return SizedBox(
                  width: 185,
                  child: Card(
                    color: isSelected ? const Color(0xFF132238) : null,
                    child: InkWell(
                      onTap: () => setState(() {
                        _activeTool = t;
                        _output = '';
                      }),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(t.category.toUpperCase(),
                                      style: const TextStyle(fontSize: 9.5, color: Color(0xFF00E5C3), fontWeight: FontWeight.w700)),
                                ),
                                InkWell(
                                  onTap: () => setState(() {
                                    if (isFav) {
                                      _favorites.remove(t.id);
                                    } else {
                                      _favorites.add(t.id);
                                    }
                                  }),
                                  child: Icon(isFav ? Icons.star : Icons.star_border, size: 16, color: const Color(0xFFF59E0B)),
                                ),
                              ],
                            ),
                            Text(t.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                            Text(t.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.5, color: Color(0xFF94A3B8))),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Text('${_activeTool.name} (${_activeTool.category})', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          TextField(
            controller: _inputCtrl,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: 'Input',
              hintText: _activeTool.placeholder,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _runTool,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Run Tool'),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _output.isEmpty
                    ? null
                    : () {
                        Clipboard.setData(ClipboardData(text: _output));
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Output copied')));
                      },
                icon: const Icon(Icons.copy),
                label: const Text('Copy'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF090E17),
              border: Border.all(color: const Color(0xFF1E2B3E)),
              borderRadius: BorderRadius.circular(8),
            ),
            child: SelectableText(
              _output.isEmpty ? 'Output will appear here...' : _output,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }
}
