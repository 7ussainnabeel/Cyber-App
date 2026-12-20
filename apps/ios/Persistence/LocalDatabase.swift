import Foundation
import SQLite3
import AegisCore

public enum DatabaseError: Error, LocalizedError {
    case openFailed(String)
    case prepareFailed(String)
    case stepFailed(String)

    public var errorDescription: String? {
        switch self {
        case .openFailed(let msg): return "SQLite open failed: \(msg)"
        case .prepareFailed(let msg): return "SQLite prepare failed: \(msg)"
        case .stepFailed(let msg): return "SQLite step failed: \(msg)"
        }
    }
}

public struct SyncQueueItem: Identifiable, Codable, Equatable, Sendable {
    public let eventId: UUID
    public let entityType: String
    public let entityId: UUID
    public let baseVersion: Int
    public let payloadJson: String
    public let isTombstone: Bool
    public let createdAt: Date

    public var id: UUID { eventId }
}

public struct SearchResultItem: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let entityType: String
    public let title: String
    public let snippet: String
    public let updatedAt: Date
}

public final class LocalDatabase: @unchecked Sendable {
    private var db: OpaquePointer?
    private let queue = DispatchQueue(label: "com.aegis.platform.sqlite")
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(path: String? = nil) throws {
        self.encoder = JSONEncoder()
        self.encoder.dateEncodingStrategy = .iso8601
        self.decoder = JSONDecoder()
        self.decoder.dateDecodingStrategy = .iso8601

        let dbPath: String
        if let path {
            dbPath = path
        } else {
            let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
                .appendingPathComponent("AegisDB", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            dbPath = dir.appendingPathComponent("aegis_core.sqlite").path
        }

        if sqlite3_open_v2(dbPath, &db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX, nil) != SQLITE_OK {
            let msg = db.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "Unknown error"
            throw DatabaseError.openFailed(msg)
        }
        try migrate()
    }

    deinit {
        if let db { sqlite3_close(db) }
    }

    private func migrate() throws {
        let sql = """
        PRAGMA journal_mode = WAL;
        CREATE TABLE IF NOT EXISTS entities (
            id TEXT PRIMARY KEY,
            entity_type TEXT NOT NULL,
            title TEXT NOT NULL,
            search_text TEXT NOT NULL,
            payload_json TEXT NOT NULL,
            version INTEGER NOT NULL DEFAULT 1,
            sync_state TEXT NOT NULL DEFAULT 'local_only',
            deleted_at TEXT,
            updated_at TEXT NOT NULL
        );
        CREATE INDEX IF NOT EXISTS idx_entities_type ON entities(entity_type);
        CREATE TABLE IF NOT EXISTS sync_queue (
            event_id TEXT PRIMARY KEY,
            entity_type TEXT NOT NULL,
            entity_id TEXT NOT NULL,
            base_version INTEGER NOT NULL,
            payload_json TEXT NOT NULL,
            is_tombstone INTEGER NOT NULL DEFAULT 0,
            created_at TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS audit_logs (
            id TEXT PRIMARY KEY,
            actor TEXT NOT NULL,
            action TEXT NOT NULL,
            target TEXT NOT NULL,
            created_at TEXT NOT NULL
        );
        """
        try exec(sql)
    }

    private func exec(_ sql: String) throws {
        var errMsg: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, sql, nil, nil, &errMsg) != SQLITE_OK {
            let msg = errMsg.map { String(cString: $0) } ?? "exec error"
            sqlite3_free(errMsg)
            throw DatabaseError.stepFailed(msg)
        }
    }

    public func upsert<T: SharedEntity>(_ entity: T, entityType: String, title: String, searchText: String, enqueueSync: Bool = true) throws {
        try queue.sync {
            let data = try encoder.encode(entity)
            guard let json = String(data: data, encoding: .utf8) else { return }
            let isoUpdated = ISO8601DateFormatter().string(from: entity.updatedAt)
            let isoDeleted = entity.deletedAt.map { ISO8601DateFormatter().string(from: $0) }

            let sql = """
            INSERT INTO entities (id, entity_type, title, search_text, payload_json, version, sync_state, deleted_at, updated_at)
            VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9)
            ON CONFLICT(id) DO UPDATE SET
                title = excluded.title,
                search_text = excluded.search_text,
                payload_json = excluded.payload_json,
                version = excluded.version,
                sync_state = excluded.sync_state,
                deleted_at = excluded.deleted_at,
                updated_at = excluded.updated_at;
            """
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
                throw DatabaseError.prepareFailed(String(cString: sqlite3_errmsg(db)))
            }
            defer { sqlite3_finalize(stmt) }

            let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
            sqlite3_bind_text(stmt, 1, entity.id.uuidString, -1, transient)
            sqlite3_bind_text(stmt, 2, entityType, -1, transient)
            sqlite3_bind_text(stmt, 3, title, -1, transient)
            sqlite3_bind_text(stmt, 4, searchText.lowercased(), -1, transient)
            sqlite3_bind_text(stmt, 5, json, -1, transient)
            sqlite3_bind_int(stmt, 6, Int32(entity.version))
            sqlite3_bind_text(stmt, 7, entity.syncState.rawValue, -1, transient)
            if let isoDeleted {
                sqlite3_bind_text(stmt, 8, isoDeleted, -1, transient)
            } else {
                sqlite3_bind_null(stmt, 8)
            }
            sqlite3_bind_text(stmt, 9, isoUpdated, -1, transient)

            guard sqlite3_step(stmt) == SQLITE_DONE else {
                throw DatabaseError.stepFailed(String(cString: sqlite3_errmsg(db)))
            }

            if enqueueSync {
                try enqueueSyncEventLocked(
                    entityType: entityType,
                    entityId: entity.id,
                    baseVersion: entity.version,
                    payloadJson: json,
                    isTombstone: entity.deletedAt != nil
                )
            }
        }
    }

    public func fetchAll<T: SharedEntity>(_ type: T.Type, entityType: String, includeDeleted: Bool = false) throws -> [T] {
        try queue.sync {
            let filter = includeDeleted ? "" : "AND deleted_at IS NULL"
            let sql = "SELECT payload_json FROM entities WHERE entity_type = ?1 \(filter) ORDER BY updated_at DESC;"
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
                throw DatabaseError.prepareFailed(String(cString: sqlite3_errmsg(db)))
            }
            defer { sqlite3_finalize(stmt) }
            let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
            sqlite3_bind_text(stmt, 1, entityType, -1, transient)

            var items: [T] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                if let cStr = sqlite3_column_text(stmt, 0) {
                    let json = String(cString: cStr)
                    if let data = json.data(using: .utf8),
                       let decoded = try? decoder.decode(T.self, from: data) {
                        items.append(decoded)
                    }
                }
            }
            return items
        }
    }

    public func tombstoneDelete(id: UUID, entityType: String) throws {
        try queue.sync {
            let now = ISO8601DateFormatter().string(from: Date())
            let sql = "UPDATE entities SET deleted_at = ?1, sync_state = 'tombstoned', version = version + 1, updated_at = ?1 WHERE id = ?2;"
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
                throw DatabaseError.prepareFailed(String(cString: sqlite3_errmsg(db)))
            }
            defer { sqlite3_finalize(stmt) }
            let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
            sqlite3_bind_text(stmt, 1, now, -1, transient)
            sqlite3_bind_text(stmt, 2, id.uuidString, -1, transient)
            guard sqlite3_step(stmt) == SQLITE_DONE else {
                throw DatabaseError.stepFailed(String(cString: sqlite3_errmsg(db)))
            }
            try enqueueSyncEventLocked(entityType: entityType, entityId: id, baseVersion: 1, payloadJson: "{}", isTombstone: true)
        }
    }

    public func search(query: String, limit: Int = 50) throws -> [SearchResultItem] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return [] }
        return try queue.sync {
            let sql = """
            SELECT id, entity_type, title, search_text, updated_at
            FROM entities
            WHERE deleted_at IS NULL AND (lower(title) LIKE ?1 OR search_text LIKE ?1)
            ORDER BY updated_at DESC
            LIMIT ?2;
            """
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
                throw DatabaseError.prepareFailed(String(cString: sqlite3_errmsg(db)))
            }
            defer { sqlite3_finalize(stmt) }
            let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
            let pattern = "%\(q)%"
            sqlite3_bind_text(stmt, 1, pattern, -1, transient)
            sqlite3_bind_int(stmt, 2, Int32(limit))

            let iso = ISO8601DateFormatter()
            var results: [SearchResultItem] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                guard let idStr = sqlite3_column_text(stmt, 0).map({ String(cString: $0) }),
                      let uuid = UUID(uuidString: idStr),
                      let etype = sqlite3_column_text(stmt, 1).map({ String(cString: $0) }),
                      let title = sqlite3_column_text(stmt, 2).map({ String(cString: $0) }),
                      let snippet = sqlite3_column_text(stmt, 3).map({ String(cString: $0) }),
                      let updStr = sqlite3_column_text(stmt, 4).map({ String(cString: $0) }) else {
                    continue
                }
                results.append(SearchResultItem(
                    id: uuid,
                    entityType: etype,
                    title: title,
                    snippet: String(snippet.prefix(120)),
                    updatedAt: iso.date(from: updStr) ?? Date()
                ))
            }
            return results
        }
    }

    private func enqueueSyncEventLocked(entityType: String, entityId: UUID, baseVersion: Int, payloadJson: String, isTombstone: Bool) throws {
        let sql = """
        INSERT INTO sync_queue (event_id, entity_type, entity_id, base_version, payload_json, is_tombstone, created_at)
        VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7);
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw DatabaseError.prepareFailed(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(stmt) }
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        sqlite3_bind_text(stmt, 1, UUID().uuidString, -1, transient)
        sqlite3_bind_text(stmt, 2, entityType, -1, transient)
        sqlite3_bind_text(stmt, 3, entityId.uuidString, -1, transient)
        sqlite3_bind_int(stmt, 4, Int32(baseVersion))
        sqlite3_bind_text(stmt, 5, payloadJson, -1, transient)
        sqlite3_bind_int(stmt, 6, isTombstone ? 1 : 0)
        sqlite3_bind_text(stmt, 7, ISO8601DateFormatter().string(from: Date()), -1, transient)
        guard sqlite3_step(stmt) == SQLITE_DONE else {
            throw DatabaseError.stepFailed(String(cString: sqlite3_errmsg(db)))
        }
    }

    public func pendingSyncEvents() throws -> [SyncQueueItem] {
        try queue.sync {
            let sql = "SELECT event_id, entity_type, entity_id, base_version, payload_json, is_tombstone, created_at FROM sync_queue ORDER BY created_at ASC;"
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
                throw DatabaseError.prepareFailed(String(cString: sqlite3_errmsg(db)))
            }
            defer { sqlite3_finalize(stmt) }
            let iso = ISO8601DateFormatter()
            var items: [SyncQueueItem] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                guard let eid = sqlite3_column_text(stmt, 0).flatMap({ UUID(uuidString: String(cString: $0)) }),
                      let etype = sqlite3_column_text(stmt, 1).map({ String(cString: $0) }),
                      let entId = sqlite3_column_text(stmt, 2).flatMap({ UUID(uuidString: String(cString: $0)) }),
                      let payload = sqlite3_column_text(stmt, 4).map({ String(cString: $0) }),
                      let createdStr = sqlite3_column_text(stmt, 6).map({ String(cString: $0) }) else {
                    continue
                }
                let ver = Int(sqlite3_column_int(stmt, 3))
                let tomb = sqlite3_column_int(stmt, 5) != 0
                items.append(SyncQueueItem(
                    eventId: eid,
                    entityType: etype,
                    entityId: entId,
                    baseVersion: ver,
                    payloadJson: payload,
                    isTombstone: tomb,
                    createdAt: iso.date(from: createdStr) ?? Date()
                ))
            }
            return items
        }
    }

    public func acknowledgeSyncEvents(_ eventIds: [UUID]) throws {
        guard !eventIds.isEmpty else { return }
        queue.sync {
            for id in eventIds {
                let sql = "DELETE FROM sync_queue WHERE event_id = ?1;"
                var stmt: OpaquePointer?
                if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
                    let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
                    sqlite3_bind_text(stmt, 1, id.uuidString, -1, transient)
                    _ = sqlite3_step(stmt)
                }
                sqlite3_finalize(stmt)
            }
        }
    }

    public func logAudit(actor: String, action: String, target: String) throws {
        try queue.sync {
            let sql = "INSERT INTO audit_logs (id, actor, action, target, created_at) VALUES (?1, ?2, ?3, ?4, ?5);"
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
                throw DatabaseError.prepareFailed(String(cString: sqlite3_errmsg(db)))
            }
            defer { sqlite3_finalize(stmt) }
            let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
            sqlite3_bind_text(stmt, 1, UUID().uuidString, -1, transient)
            sqlite3_bind_text(stmt, 2, actor, -1, transient)
            sqlite3_bind_text(stmt, 3, action, -1, transient)
            sqlite3_bind_text(stmt, 4, target, -1, transient)
            sqlite3_bind_text(stmt, 5, ISO8601DateFormatter().string(from: Date()), -1, transient)
            _ = sqlite3_step(stmt)
        }
    }
}
