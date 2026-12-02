import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'unified_db.dart';

/// Shared data-access helpers for the single unified SQLite database.
/// Automatically queues offline mutations for syncable tables into `sync_outbox`
/// so they are pushed to the server as soon as connectivity returns.
class UnifiedRepository {
  UnifiedRepository._();
  static final UnifiedRepository instance = UnifiedRepository._();

  /// Vault tables (`vault_credentials`, `vault_totp`) are intentionally excluded
  /// from general platform sync outbox to prevent secret exposure.
  static const _syncableTables = {
    'services',
    'security_findings',
    'it_assets',
    'work_items',
    'api_requests',
    'knowledge_items',
    'hardware_records',
    'rack_devices',
    'rack_connections',
    'scan_reports',
  };

  Future<Database> get _db => UnifiedDatabase.instance.database;

  Future<void> _queueOutbox(
    Database db,
    String table,
    String entityId,
    String operation,
    Map<String, Object?> payload,
  ) async {
    if (!_syncableTables.contains(table)) return;
    await db.insert('sync_outbox', {
      'entity_table': table,
      'entity_id': entityId,
      'operation': operation,
      'payload_json': jsonEncode(payload),
      'synced': 0,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, dynamic>>> listAll(
    String table, {
    String? where,
    List<Object?>? whereArgs,
    String? orderBy,
  }) async {
    final db = await _db;
    return db.query(table, where: where, whereArgs: whereArgs, orderBy: orderBy);
  }

  Future<int> insertRow(String table, Map<String, Object?> values) async {
    final db = await _db;
    final id = await db.insert(table, values);
    await _queueOutbox(db, table, id.toString(), 'insert', values);
    return id;
  }

  Future<int> updateRow(
    String table,
    Map<String, Object?> values,
    String where,
    List<Object?> whereArgs,
  ) async {
    final db = await _db;
    final count = await db.update(table, values, where: where, whereArgs: whereArgs);
    final entityId = whereArgs.isNotEmpty ? whereArgs.first.toString() : 'batch';
    await _queueOutbox(db, table, entityId, 'update', values);
    return count;
  }

  Future<int> deleteById(String table, Object id, {String idColumn = 'id'}) async {
    final db = await _db;
    final count = await db.delete(table, where: '$idColumn = ?', whereArgs: [id]);
    await _queueOutbox(db, table, id.toString(), 'delete', {idColumn: id});
    return count;
  }

  Future<Map<String, int>> getDashboardCounts() async {
    final db = await _db;
    Future<int> count(String table) async {
      final res = await db.rawQuery('SELECT COUNT(*) as c FROM $table');
      return Sqflite.firstIntValue(res) ?? 0;
    }

    final outboxPending = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) as c FROM sync_outbox WHERE synced = 0'),
        ) ??
        0;

    return {
      'services': await count('services'),
      'vault_credentials': await count('vault_credentials'),
      'vault_totp': await count('vault_totp'),
      'security_findings': await count('security_findings'),
      'it_assets': await count('it_assets'),
      'work_items': await count('work_items'),
      'api_requests': await count('api_requests'),
      'knowledge_items': await count('knowledge_items'),
      'hardware_records': await count('hardware_records'),
      'sync_pending': outboxPending,
    };
  }
}
