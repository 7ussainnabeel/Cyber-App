import 'dart:async';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Single unified offline-first SQLite database for the mobile application.
/// Unifies local state, caches, vaults, operations, security findings,
/// API collections, knowledge cheat sheets, and service endpoints.
class UnifiedDatabase {
  UnifiedDatabase._();
  static final UnifiedDatabase instance = UnifiedDatabase._();

  static const _dbName = 'unified_platform.db';
  static const _dbVersion = 1;

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, _dbName);
    return openDatabase(
      fullPath,
      version: _dbVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    // 1. Service Registry (all upstream GitHub services & local sync state)
    await db.execute('''
      CREATE TABLE services (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        category TEXT NOT NULL,
        upstream_url TEXT NOT NULL,
        endpoint_url TEXT,
        execution_mode TEXT NOT NULL, -- local_native | remote_api | hybrid
        status TEXT NOT NULL DEFAULT 'configured',
        notes TEXT,
        updated_at TEXT NOT NULL
      )
    ''');

    // 2. Password Vault (Bitwarden / Vaultwarden / KeePassXC unified local store)
    await db.execute('''
      CREATE TABLE vault_credentials (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        username TEXT NOT NULL,
        secret TEXT NOT NULL,
        url TEXT,
        category TEXT NOT NULL DEFAULT 'General',
        notes TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    // 3. Authenticator Vault (2FAuth TOTP/HOTP unified local store)
    await db.execute('''
      CREATE TABLE vault_totp (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        issuer TEXT NOT NULL,
        account TEXT NOT NULL,
        secret_base32 TEXT NOT NULL,
        digits INTEGER NOT NULL DEFAULT 6,
        period INTEGER NOT NULL DEFAULT 30,
        algorithm TEXT NOT NULL DEFAULT 'SHA1',
        created_at TEXT NOT NULL
      )
    ''');

    // 4. Cybersecurity & Threat Intelligence (Wazuh, Suricata, Zeek, Nmap, Greenbone, ZAP, Nuclei, Trivy, Gitleaks, MobSF, TheHive)
    await db.execute('''
      CREATE TABLE security_findings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        source TEXT NOT NULL,
        severity TEXT NOT NULL, -- critical | high | medium | low | info
        title TEXT NOT NULL,
        target TEXT NOT NULL,
        description TEXT,
        status TEXT NOT NULL DEFAULT 'open', -- open | investigating | remediated | accepted
        detected_at TEXT NOT NULL
      )
    ''');

    // 5. IT Assets & Infrastructure & Racks (Snipe-IT, GLPI, Rackline, Proxmox, Pi-hole, Headscale)
    await db.execute('''
      CREATE TABLE it_assets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        asset_tag TEXT NOT NULL,
        name TEXT NOT NULL,
        asset_type TEXT NOT NULL, -- server | rack | network | endpoint | mobile | vm
        ip_address TEXT,
        location TEXT,
        status TEXT NOT NULL DEFAULT 'active',
        specs TEXT,
        updated_at TEXT NOT NULL
      )
    ''');

    // 6. Projects, Tasks & Support Tickets (Plane, Vikunja, OpenProject, Zammad, FreeScout)
    await db.execute('''
      CREATE TABLE work_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        item_type TEXT NOT NULL, -- task | ticket | incident
        title TEXT NOT NULL,
        description TEXT,
        priority TEXT NOT NULL DEFAULT 'medium',
        status TEXT NOT NULL DEFAULT 'open', -- open | in_progress | done | closed
        assignee TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    // 7. API Studio Collections & History
    await db.execute('''
      CREATE TABLE api_requests (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        collection_name TEXT NOT NULL DEFAULT 'Default',
        name TEXT NOT NULL,
        method TEXT NOT NULL,
        url TEXT NOT NULL,
        headers_json TEXT NOT NULL DEFAULT '{}',
        body TEXT,
        last_status INTEGER,
        last_response TEXT,
        updated_at TEXT NOT NULL
      )
    ''');

    // 8. Knowledge Center, Cheat Sheets, Notes & Project NOMAD (AFFiNE, BookStack, Wiki.js, NOMAD)
    await db.execute('''
      CREATE TABLE knowledge_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category TEXT NOT NULL,
        title TEXT NOT NULL,
        content TEXT NOT NULL,
        tags TEXT,
        is_offline_pinned INTEGER NOT NULL DEFAULT 1,
        updated_at TEXT NOT NULL
      )
    ''');

    // 9. Hardware Lab, NFC Profiles & BitChat Mesh Log (NFC Lab, Dolphy, BitChat)
    await db.execute('''
      CREATE TABLE hardware_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        module TEXT NOT NULL, -- nfc | dolphy | bitchat
        title TEXT NOT NULL,
        payload TEXT NOT NULL,
        metadata TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    // 10. Offline Sync Outbox Queue
    await db.execute('''
      CREATE TABLE sync_outbox (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        entity_table TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        operation TEXT NOT NULL, -- insert | update | delete
        payload_json TEXT NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');

    await _seedInitialKnowledge(db);
  }

  Future<void> _seedInitialKnowledge(Database db) async {
    final now = DateTime.now().toIso8601String();
    final seeds = [
      {
        'category': 'Linux',
        'title': 'Networking & Socket Inspection (ss / ip / tcpdump)',
        'content':
            'ip addr show\nip route show\nss -tulnp\ntcpdump -i any -nn port 443\nlsof -i :8080',
        'tags': 'linux,network,diagnostics',
      },
      {
        'category': 'Cybersecurity',
        'title': 'Authorized Nmap Discovery & Service Enumeration',
        'content':
            'nmap -sn 192.168.1.0/24\nnmap -sV -sC -oA scan_out <target>\nnmap --script vuln <target>',
        'tags': 'nmap,security,recon',
      },
      {
        'category': 'Containers',
        'title': 'Docker & Compose Operations',
        'content':
            'docker compose ps\ndocker compose logs -f --tail=100\ndocker stats --no-stream\ndocker system df',
        'tags': 'docker,devops,containers',
      },
      {
        'category': 'Git',
        'title': 'Git Forensics & Branch Hygiene',
        'content':
            'git status -sb\ngit log --oneline --graph --decorate -n 20\ngit diff --staged\ngit worktree list',
        'tags': 'git,vcs,dev',
      },
      {
        'category': 'SQL',
        'title': 'SQLite & PostgreSQL Quick Reference',
        'content':
            'PRAGMA table_info(table_name);\nEXPLAIN QUERY PLAN SELECT ...;\n\\dt+ (psql tables)\npg_isready -U user',
        'tags': 'sql,sqlite,postgres',
      },
    ];

    for (final item in seeds) {
      await db.insert('knowledge_items', {
        ...item,
        'is_offline_pinned': 1,
        'updated_at': now,
      });
    }
  }
}
