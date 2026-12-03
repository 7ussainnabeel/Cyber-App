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
  static const _dbVersion = 3;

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
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createV2Tables(db);
      await _seedInitialRackline(db);
    }
    if (oldVersion < 3) {
      await _createV3Tables(db);
      await _seedRackCabinets(db);
    }
  }

  Future<void> _createV3Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS rack_cabinets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        units INTEGER NOT NULL DEFAULT 42,
        rack_type TEXT NOT NULL DEFAULT '4-Post Cabinet',
        location TEXT,
        created_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> _seedRackCabinets(Database db) async {
    final existing = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM rack_cabinets')) ?? 0;
    if (existing > 0) return;
    final now = DateTime.now().toIso8601String();
    final racks = [
      {'name': 'RACK-A1', 'units': 42, 'rack_type': 'Datacenter 4-Post', 'location': 'DC Row A', 'created_at': now},
      {'name': 'RACK-A2', 'units': 24, 'rack_type': 'Half Rack', 'location': 'DC Row A', 'created_at': now},
      {'name': 'OFFICE-18U', 'units': 18, 'rack_type': 'Small Business', 'location': 'HQ Floor 2', 'created_at': now},
      {'name': 'HOMELAB-16U', 'units': 16, 'rack_type': 'DIY Open Frame', 'location': 'Lab', 'created_at': now},
      {'name': 'SECURITY-12U', 'units': 12, 'rack_type': 'PoE NVR Cabinet', 'location': 'IDF-1', 'created_at': now},
      {'name': 'CLOSET-9U', 'units': 9, 'rack_type': 'Wall Cabinet', 'location': 'Branch Closet', 'created_at': now},
    ];
    for (final r in racks) {
      await db.insert('rack_cabinets', r, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }

  Future<void> _createV2Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS rack_devices (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        rack_name TEXT NOT NULL DEFAULT 'RACK-A1',
        u_start INTEGER NOT NULL,
        u_height INTEGER NOT NULL DEFAULT 1,
        asset_tag TEXT NOT NULL,
        device_name TEXT NOT NULL,
        device_type TEXT NOT NULL DEFAULT 'server',
        power_watts INTEGER NOT NULL DEFAULT 250,
        ports_count INTEGER NOT NULL DEFAULT 4,
        color_hex TEXT NOT NULL DEFAULT '#0EA5E9',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS rack_connections (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        rack_name TEXT NOT NULL DEFAULT 'RACK-A1',
        src_device TEXT NOT NULL,
        src_port TEXT NOT NULL,
        dst_device TEXT NOT NULL,
        dst_port TEXT NOT NULL,
        cable_type TEXT NOT NULL DEFAULT 'Cat6A',
        vlan TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS kdbx_databases (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        filename TEXT NOT NULL,
        format TEXT NOT NULL,
        version_info TEXT,
        entry_count INTEGER NOT NULL DEFAULT 0,
        size_bytes INTEGER NOT NULL DEFAULT 0,
        sha256_hash TEXT NOT NULL,
        file_path TEXT,
        imported_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS scan_reports (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        scan_type TEXT NOT NULL,
        target TEXT NOT NULL,
        summary TEXT NOT NULL,
        open_ports_json TEXT,
        report_text TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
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

    await _createV2Tables(db);
    await _createV3Tables(db);
    await _seedInitialKnowledge(db);
    await _seedInitialRackline(db);
    await _seedRackCabinets(db);
  }

  Future<void> _seedInitialRackline(Database db) async {
    final existing = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM rack_devices')) ?? 0;
    if (existing > 0) return;
    final now = DateTime.now().toIso8601String();
    final devices = [
      {'rack_name': 'RACK-A1', 'u_start': 42, 'u_height': 1, 'asset_tag': 'SW-CORE-01', 'device_name': 'Core Switch 48P', 'device_type': 'switch', 'power_watts': 180, 'ports_count': 48, 'color_hex': '#00E5C3', 'created_at': now},
      {'rack_name': 'RACK-A1', 'u_start': 40, 'u_height': 1, 'asset_tag': 'FW-EDGE-01', 'device_name': 'Edge Firewall', 'device_type': 'firewall', 'power_watts': 140, 'ports_count': 8, 'color_hex': '#FF4D5A', 'created_at': now},
      {'rack_name': 'RACK-A1', 'u_start': 38, 'u_height': 2, 'asset_tag': 'PVE-NODE-01', 'device_name': 'Proxmox Hypervisor 01', 'device_type': 'server', 'power_watts': 420, 'ports_count': 4, 'color_hex': '#0EA5E9', 'created_at': now},
      {'rack_name': 'RACK-A1', 'u_start': 1, 'u_height': 1, 'asset_tag': 'PDU-A1', 'device_name': 'Smart PDU A', 'device_type': 'pdu', 'power_watts': 25, 'ports_count': 12, 'color_hex': '#F59E0B', 'created_at': now},
    ];
    for (final d in devices) {
      await db.insert('rack_devices', d);
    }
    await db.insert('rack_connections', {
      'rack_name': 'RACK-A1',
      'src_device': 'Edge Firewall',
      'src_port': 'eth1 (LAN)',
      'dst_device': 'Core Switch 48P',
      'dst_port': 'SFP+49',
      'cable_type': 'Fiber OM4',
      'vlan': 'VLAN 10 (MGMT)',
      'created_at': now,
    });
    await db.insert('rack_connections', {
      'rack_name': 'RACK-A1',
      'src_device': 'Core Switch 48P',
      'src_port': 'Gi1/0/1',
      'dst_device': 'Proxmox Hypervisor 01',
      'dst_port': 'eno1',
      'cable_type': 'Cat6A',
      'vlan': 'VLAN 20 (VM)',
      'created_at': now,
    });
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
