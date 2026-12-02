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

  Future<int> syncIfOnline({
    String? baseUrl,
    required String jwtToken,
    required String deviceId,
  }) async {
    final target = (baseUrl ?? ServerConfig.baseUrl).replaceAll(RegExp(r'/$'), '');
    final online = await isServerReachable(baseUrl: target);
    if (!online) return 0;
    return pushPending(baseUrl: target, jwtToken: jwtToken, deviceId: deviceId);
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
