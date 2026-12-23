package com.aegis.platform.database

import android.content.ContentValues
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import com.aegis.platform.core.InfrastructureAsset
import com.aegis.platform.core.KnowledgeDocument
import com.aegis.platform.core.ProjectTask
import com.aegis.platform.core.SecurityFinding
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import java.util.UUID

@Serializable
data class SyncQueueItem(
    val eventId: String,
    val entityType: String,
    val entityId: String,
    val baseVersion: Int,
    val payloadJson: String,
    val isTombstone: Boolean,
    val createdAtEpochMs: Long
)

data class SearchResultItem(
    val id: String,
    val entityType: String,
    val title: String,
    val snippet: String
)

class LocalDatabase(context: Context) : SQLiteOpenHelper(context, "aegis_core.sqlite", null, 1) {
    private val json = Json { ignoreUnknownKeys = true }

    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL("""
            CREATE TABLE IF NOT EXISTS entities (
                id TEXT PRIMARY KEY,
                entity_type TEXT NOT NULL,
                title TEXT NOT NULL,
                search_text TEXT NOT NULL,
                payload_json TEXT NOT NULL,
                version INTEGER NOT NULL DEFAULT 1,
                sync_state TEXT NOT NULL DEFAULT 'local_only',
                deleted_at INTEGER,
                updated_at INTEGER NOT NULL
            )
        """.trimIndent())
        db.execSQL("CREATE INDEX IF NOT EXISTS idx_entities_type ON entities(entity_type)")
        db.execSQL("""
            CREATE TABLE IF NOT EXISTS sync_queue (
                event_id TEXT PRIMARY KEY,
                entity_type TEXT NOT NULL,
                entity_id TEXT NOT NULL,
                base_version INTEGER NOT NULL,
                payload_json TEXT NOT NULL,
                is_tombstone INTEGER NOT NULL DEFAULT 0,
                created_at INTEGER NOT NULL
            )
        """.trimIndent())
        db.execSQL("""
            CREATE TABLE IF NOT EXISTS audit_logs (
                id TEXT PRIMARY KEY,
                actor TEXT NOT NULL,
                action TEXT NOT NULL,
                target TEXT NOT NULL,
                created_at INTEGER NOT NULL
            )
        """.trimIndent())
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) = Unit

    fun upsertTask(task: ProjectTask) {
        val payload = json.encodeToString(task)
        upsertRaw(task.id, "ProjectTask", task.title, "${task.projectName} ${task.title} ${task.details}", payload, task.version, task.syncState.name, task.updatedAtEpochMs)
    }

    fun upsertFinding(finding: SecurityFinding) {
        val payload = json.encodeToString(finding)
        upsertRaw(finding.id, "SecurityFinding", finding.title, "${finding.title} ${finding.affectedAsset} ${finding.cveId ?: ""} ${finding.provenance}", payload, finding.version, finding.syncState.name, finding.updatedAtEpochMs)
    }

    fun upsertAsset(asset: InfrastructureAsset) {
        val payload = json.encodeToString(asset)
        upsertRaw(asset.id, "InfrastructureAsset", asset.name, "${asset.assetTag} ${asset.name} ${asset.category} ${asset.rackName ?: ""} ${asset.ipAddress ?: ""}", payload, asset.version, asset.syncState.name, asset.updatedAtEpochMs)
    }

    fun upsertDocument(doc: KnowledgeDocument) {
        val payload = json.encodeToString(doc)
        upsertRaw(doc.id, "KnowledgeDocument", doc.title, "${doc.title} ${doc.category} ${doc.markdownBody}", payload, doc.version, doc.syncState.name, doc.updatedAtEpochMs)
    }

    private fun upsertRaw(
        id: String,
        entityType: String,
        title: String,
        searchText: String,
        payloadJson: String,
        version: Int,
        syncState: String,
        updatedAt: Long
    ) {
        val cv = ContentValues().apply {
            put("id", id)
            put("entity_type", entityType)
            put("title", title)
            put("search_text", searchText.lowercase())
            put("payload_json", payloadJson)
            put("version", version)
            put("sync_state", syncState)
            put("updated_at", updatedAt)
        }
        writableDatabase.insertWithOnConflict("entities", null, cv, SQLiteDatabase.CONFLICT_REPLACE)

        val qcv = ContentValues().apply {
            put("event_id", UUID.randomUUID().toString())
            put("entity_type", entityType)
            put("entity_id", id)
            put("base_version", version)
            put("payload_json", payloadJson)
            put("is_tombstone", 0)
            put("created_at", System.currentTimeMillis())
        }
        writableDatabase.insert("sync_queue", null, qcv)
    }

    fun fetchTasks(): List<ProjectTask> = fetchByType("ProjectTask") { json.decodeFromString(it) }
    fun fetchFindings(): List<SecurityFinding> = fetchByType("SecurityFinding") { json.decodeFromString(it) }
    fun fetchAssets(): List<InfrastructureAsset> = fetchByType("InfrastructureAsset") { json.decodeFromString(it) }
    fun fetchDocuments(): List<KnowledgeDocument> = fetchByType("KnowledgeDocument") { json.decodeFromString(it) }

    fun deleteEntity(id: String, entityType: String) {
        val now = System.currentTimeMillis()
        val cv = ContentValues().apply {
            put("deleted_at", now)
            put("sync_state", "tombstoned")
            put("updated_at", now)
        }
        writableDatabase.update("entities", cv, "id = ?", arrayOf(id))
        val qcv = ContentValues().apply {
            put("event_id", UUID.randomUUID().toString())
            put("entity_type", entityType)
            put("entity_id", id)
            put("base_version", 1)
            put("payload_json", "{}")
            put("is_tombstone", 1)
            put("created_at", now)
        }
        writableDatabase.insert("sync_queue", null, qcv)
    }

    private inline fun <T> fetchByType(entityType: String, decode: (String) -> T): List<T> {
        val out = mutableListOf<T>()
        readableDatabase.rawQuery(
            "SELECT payload_json FROM entities WHERE entity_type = ? AND deleted_at IS NULL ORDER BY updated_at DESC",
            arrayOf(entityType)
        ).use { c ->
            while (c.moveToNext()) {
                runCatching { decode(c.getString(0)) }.getOrNull()?.let { out.add(it) }
            }
        }
        return out
    }

    fun search(query: String): List<SearchResultItem> {
        val q = query.trim().lowercase()
        if (q.isEmpty()) return emptyList()
        val pattern = "%$q%"
        val out = mutableListOf<SearchResultItem>()
        readableDatabase.rawQuery(
            "SELECT id, entity_type, title, search_text FROM entities WHERE deleted_at IS NULL AND (lower(title) LIKE ? OR search_text LIKE ?) LIMIT 50",
            arrayOf(pattern, pattern)
        ).use { c ->
            while (c.moveToNext()) {
                out.add(SearchResultItem(c.getString(0), c.getString(1), c.getString(2), c.getString(3).take(120)))
            }
        }
        return out
    }

    fun pendingSyncCount(): Int {
        readableDatabase.rawQuery("SELECT COUNT(*) FROM sync_queue", null).use { c ->
            return if (c.moveToFirst()) c.getInt(0) else 0
        }
    }

    fun pendingSyncEvents(): List<SyncQueueItem> {
        val out = mutableListOf<SyncQueueItem>()
        readableDatabase.rawQuery(
            "SELECT event_id, entity_type, entity_id, base_version, payload_json, is_tombstone, created_at FROM sync_queue ORDER BY created_at ASC",
            null
        ).use { c ->
            while (c.moveToNext()) {
                out.add(
                    SyncQueueItem(
                        eventId = c.getString(0),
                        entityType = c.getString(1),
                        entityId = c.getString(2),
                        baseVersion = c.getInt(3),
                        payloadJson = c.getString(4),
                        isTombstone = c.getInt(5) != 0,
                        createdAtEpochMs = c.getLong(6)
                    )
                )
            }
        }
        return out
    }

    fun acknowledgeSyncEvents(eventIds: List<String>) {
        eventIds.forEach { eid ->
            writableDatabase.delete("sync_queue", "event_id = ?", arrayOf(eid))
        }
    }

    fun applyPulledEntity(entityType: String, entityId: String, payloadJson: String, isTombstone: Boolean) {
        if (isTombstone) {
            writableDatabase.delete("entities", "id = ?", arrayOf(entityId))
            return
        }
        val title: String
        val search: String
        when (entityType) {
            "ProjectTask" -> {
                val m = runCatching { json.decodeFromString<ProjectTask>(payloadJson) }.getOrNull() ?: return
                title = m.title; search = "${m.projectName} ${m.title} ${m.details}"
            }
            "SecurityFinding" -> {
                val m = runCatching { json.decodeFromString<SecurityFinding>(payloadJson) }.getOrNull() ?: return
                title = m.title; search = "${m.title} ${m.affectedAsset} ${m.cveId ?: ""}"
            }
            "InfrastructureAsset" -> {
                val m = runCatching { json.decodeFromString<InfrastructureAsset>(payloadJson) }.getOrNull() ?: return
                title = m.name; search = "${m.assetTag} ${m.name} ${m.category} ${m.rackName ?: ""} ${m.ipAddress ?: ""}"
            }
            "KnowledgeDocument" -> {
                val m = runCatching { json.decodeFromString<KnowledgeDocument>(payloadJson) }.getOrNull() ?: return
                title = m.title; search = "${m.title} ${m.category} ${m.markdownBody}"
            }
            else -> return
        }
        val cv = ContentValues().apply {
            put("id", entityId)
            put("entity_type", entityType)
            put("title", title)
            put("search_text", search.lowercase())
            put("payload_json", payloadJson)
            put("version", 1)
            put("sync_state", "synced")
            put("updated_at", System.currentTimeMillis())
        }
        writableDatabase.insertWithOnConflict("entities", null, cv, SQLiteDatabase.CONFLICT_REPLACE)
    }
}
