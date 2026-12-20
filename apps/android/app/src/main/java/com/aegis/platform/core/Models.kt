package com.aegis.platform.core

import kotlinx.serialization.Serializable
import java.util.UUID

enum class AppLanguage(val code: String, val displayName: String, val isRtl: Boolean) {
    ENGLISH("en", "English", false),
    ARABIC("ar", "العربية", true)
}

enum class AccentPreset(val label: String, val argb: Long) {
    CYBER_CYAN("Cyber Cyan", 0xFF06B6D4),
    EMERALD_SEC("Emerald SecOps", 0xFF10B981),
    AMBER_OPS("Amber Ops", 0xFFF59E0B),
    CRIMSON_ALERT("Crimson Alert", 0xFFE11D48),
    INDIGO_CORE("Indigo Core", 0xFF6366F1)
}

@Serializable
enum class SyncState {
    local_only, pending_push, synced, conflict, tombstoned
}

@Serializable
enum class FindingSeverity { Critical, High, Medium, Low, Info }

@Serializable
enum class TaskPriority { Urgent, High, Medium, Low }

@Serializable
enum class TaskColumn(val label: String) {
    Backlog("Backlog"),
    InProgress("In Progress"),
    Review("Review"),
    Done("Done")
}

@Serializable
data class SecurityFinding(
    val id: String = UUID.randomUUID().toString(),
    val ownerId: String = "local-user",
    val deviceId: String = "android-device",
    val createdAtEpochMs: Long = System.currentTimeMillis(),
    val updatedAtEpochMs: Long = System.currentTimeMillis(),
    val version: Int = 1,
    val syncState: SyncState = SyncState.local_only,
    val deletedAtEpochMs: Long? = null,
    val provenance: String,
    val title: String,
    val severity: FindingSeverity,
    val cveId: String? = null,
    val affectedAsset: String,
    val evidence: String,
    val status: String = "Open",
    val remediation: String = ""
)

@Serializable
data class ProjectTask(
    val id: String = UUID.randomUUID().toString(),
    val ownerId: String = "local-user",
    val deviceId: String = "android-device",
    val createdAtEpochMs: Long = System.currentTimeMillis(),
    val updatedAtEpochMs: Long = System.currentTimeMillis(),
    val version: Int = 1,
    val syncState: SyncState = SyncState.local_only,
    val deletedAtEpochMs: Long? = null,
    val provenance: String = "local",
    val projectName: String,
    val title: String,
    val details: String = "",
    val column: TaskColumn = TaskColumn.Backlog,
    val priority: TaskPriority = TaskPriority.Medium,
    val labels: List<String> = emptyList()
)

@Serializable
data class InfrastructureAsset(
    val id: String = UUID.randomUUID().toString(),
    val assetTag: String,
    val name: String,
    val category: String,
    val rackName: String? = null,
    val rackUnitStart: Int? = null,
    val rackUnitHeight: Int? = null,
    val ipAddress: String? = null,
    val status: String = "Online",
    val updatedAtEpochMs: Long = System.currentTimeMillis(),
    val version: Int = 1,
    val syncState: SyncState = SyncState.local_only
)

@Serializable
data class KnowledgeDocument(
    val id: String = UUID.randomUUID().toString(),
    val title: String,
    val category: String,
    val markdownBody: String,
    val tags: List<String> = emptyList(),
    val updatedAtEpochMs: Long = System.currentTimeMillis(),
    val version: Int = 1,
    val syncState: SyncState = SyncState.local_only
)
