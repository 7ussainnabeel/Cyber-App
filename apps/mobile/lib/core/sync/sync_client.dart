import 'dart:convert';
import 'dart:io';
import '../config/server_config.dart';
import '../database/unified_db.dart';

/// Offline-first sync client that keeps all items locally in unified_platform.db
/// when offline and pushes queued `sync_outbox` mutations when the configured
/// domain is reachable.
class SyncClient {
  SyncClient._();
  static final SyncClient instance = SyncClient._();

  Future<bool> isServerReachable({String? baseUrl}) async {
    final target = (baseUrl ?? ServerConfig.baseUrl).replaceAll(RegExp(r'/$'), '');
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final req = await client.getUrl(Uri.parse('$target/health'));
      final resp = await req.close();
      return resp.statusCode >= 200 && resp.statusCode < 300;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  Future<String> authenticate({
    String? baseUrl,
    required String username,
    required String password,
    String? email,
    bool register = false,
  }) async {
    final target = (baseUrl ?? ServerConfig.baseUrl).replaceAll(RegExp(r'/$'), '');
    final path = register ? '/api/v1/auth/register' : '/api/v1/auth/login';
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.postUrl(Uri.parse('$target$path'));
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      req.write(jsonEncode({
        'username': username,
        'password': password,
        if (register && email != null && email.isNotEmpty) 'email': email,
      }));
      final resp = await req.close();
      final body = await resp.transform(utf8.decoder).join();
      final parsed = jsonDecode(body) as Map<String, dynamic>;
      if (resp.statusCode < 200 || resp.statusCode >= 300 || parsed['token'] == null) {
        throw HttpException(parsed['error']?.toString() ?? 'Auth failed (${resp.statusCode})');
      }
      ServerConfig.baseUrl = target;
      ServerConfig.jwtToken = parsed['token'] as String;
      ServerConfig.username = username;
      return ServerConfig.jwtToken!;
    } finally {
      client.close(force: true);
    }
  }

  Future<({int pushed, int pulled})> syncIfOnline({
    String? baseUrl,
    required String jwtToken,
    required String deviceId,
  }) async {
    final target = (baseUrl ?? ServerConfig.baseUrl).replaceAll(RegExp(r'/$'), '');
    final online = await isServerReachable(baseUrl: target);
    if (!online) return (pushed: 0, pulled: 0);
    final pushed = await pushPending(baseUrl: target, jwtToken: jwtToken, deviceId: deviceId);
    final pulled = await pullSnapshot(baseUrl: target, jwtToken: jwtToken);
    return (pushed: pushed, pulled: pulled);
  }

  Future<int> pullSnapshot({
    String? baseUrl,
    required String jwtToken,
  }) async {
    final target = (baseUrl ?? ServerConfig.baseUrl).replaceAll(RegExp(r'/$'), '');
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(Uri.parse('$target/api/v1/sync/snapshot'));
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $jwtToken');
      final resp = await req.close();
      if (resp.statusCode < 200 || resp.statusCode >= 300) return 0;
      final body = await resp.transform(utf8.decoder).join();
      final snap = jsonDecode(body) as Map<String, dynamic>;
      final db = await UnifiedDatabase.instance.database;
      int merged = 0;

      // Merge Web-created Assets
      final existingAssets = (await db.query('it_assets', columns: ['asset_tag'])).map((r) => r['asset_tag']).toSet();
      for (final a in (snap['assets'] as List? ?? [])) {
        final tag = a['asset_tag']?.toString() ?? '';
        if (tag.isNotEmpty && !existingAssets.contains(tag)) {
          await db.insert('it_assets', {
            'asset_tag': tag,
            'name': a['name'] ?? 'Server Asset',
            'asset_type': a['asset_type'] ?? 'server',
            'ip_address': a['ip_address'] ?? '',
            'location': a['location'] ?? '',
            'status': a['status'] ?? 'active',
            'updated_at': a['updated_at'] ?? DateTime.now().toIso8601String(),
          });
          merged++;
        }
      }

      // Merge Web-created Work Items / Tickets
      final existingWork = (await db.query('work_items', columns: ['title'])).map((r) => r['title']).toSet();
      for (final w in (snap['workItems'] as List? ?? [])) {
        final title = w['title']?.toString() ?? '';
        if (title.isNotEmpty && !existingWork.contains(title)) {
          await db.insert('work_items', {
            'item_type': w['item_type'] ?? 'ticket',
            'title': title,
            'description': w['description'] ?? '',
            'priority': w['priority'] ?? 'medium',
            'status': w['status'] ?? 'open',
            'assignee': w['assignee'] ?? '',
            'created_at': w['created_at'] ?? DateTime.now().toIso8601String(),
          });
          merged++;
        }
      }

      // Merge Web-created Security Findings
      final existingFindings = (await db.query('security_findings', columns: ['title'])).map((r) => r['title']).toSet();
      for (final f in (snap['findings'] as List? ?? [])) {
        final title = f['title']?.toString() ?? '';
        if (title.isNotEmpty && !existingFindings.contains(title)) {
          await db.insert('security_findings', {
            'source': f['source_engine'] ?? 'Server',
            'severity': f['severity'] ?? 'medium',
            'title': title,
            'target': f['target'] ?? '',
            'description': f['description'] ?? '',
            'status': f['status'] ?? 'open',
            'detected_at': f['detected_at'] ?? DateTime.now().toIso8601String(),
          });
          merged++;
        }
      }

      // Merge Web-created Knowledge Runbooks
      final existingDocs = (await db.query('knowledge_items', columns: ['title'])).map((r) => r['title']).toSet();
      for (final k in (snap['knowledge'] as List? ?? [])) {
        final title = k['title']?.toString() ?? '';
        if (title.isNotEmpty && !existingDocs.contains(title)) {
          final tags = k['tags'] is List ? (k['tags'] as List).join(',') : (k['tags']?.toString() ?? '');
          await db.insert('knowledge_items', {
            'category': k['category'] ?? 'General',
            'title': title,
            'content': k['content'] ?? '',
            'tags': tags,
            'is_offline_pinned': 1,
            'updated_at': k['updated_at'] ?? DateTime.now().toIso8601String(),
          });
          merged++;
        }
      }

      return merged;
    } finally {
      client.close(force: true);
    }
  }

  Future<int> pushPending({
    String? baseUrl,
    required String jwtToken,
    required String deviceId,
  }) async {
    final target = (baseUrl ?? ServerConfig.baseUrl).replaceAll(RegExp(r'/$'), '');
    final db = await UnifiedDatabase.instance.database;
    final pending = await db.query('sync_outbox', where: 'synced = 0', orderBy: 'id ASC');
    if (pending.isEmpty) return 0;

    final mutations = pending
        .map((row) => {
              'entityTable': row['entity_table'],
              'entityId': row['entity_id'],
              'operation': row['operation'],
              'payload': jsonDecode(row['payload_json'] as String),
            })
        .toList();

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final uri = Uri.parse('$target/api/v1/sync/push');
      final req = await client.postUrl(uri);
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $jwtToken');
      req.write(jsonEncode({'deviceId': deviceId, 'mutations': mutations}));
      final resp = await req.close();
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw HttpException('Sync failed with HTTP ${resp.statusCode}');
      }
      final ids = pending.map((r) => r['id']).toList();
      final placeholders = List.filled(ids.length, '?').join(',');
      await db.rawUpdate('UPDATE sync_outbox SET synced = 1 WHERE id IN ($placeholders)', ids);
      return pending.length;
    } finally {
      client.close(force: true);
    }
  }
}
