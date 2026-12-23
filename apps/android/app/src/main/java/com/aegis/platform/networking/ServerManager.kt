package com.aegis.platform.networking

import android.content.Context
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONObject
import java.util.UUID
import java.util.concurrent.TimeUnit

@Serializable
data class DockerServerEntry(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val serverUrl: String,
    val pairingToken: String = "",
    val enabledProfiles: List<String> = listOf("core"),
    val isPaired: Boolean = false,
    val backendVersion: String? = null
)

class ServerManager(context: Context) {
    private val prefs = context.getSharedPreferences("aegis_servers", Context.MODE_PRIVATE)
    private val json = Json { ignoreUnknownKeys = true }
    private val client = OkHttpClient.Builder()
        .connectTimeout(10, TimeUnit.SECONDS)
        .readTimeout(10, TimeUnit.SECONDS)
        .build()

    fun loadServers(): List<DockerServerEntry> {
        val raw = prefs.getString("servers_json", null) ?: return emptyList()
        return runCatching { json.decodeFromString<List<DockerServerEntry>>(raw) }.getOrElse { emptyList() }
    }

    fun saveServers(servers: List<DockerServerEntry>) {
        prefs.edit().putString("servers_json", json.encodeToString(servers)).apply()
    }

    fun normalizeUrl(raw: String): String {
        var trimmed = raw.trim().trimEnd('/')
        if (trimmed.isNotEmpty() && !trimmed.startsWith("http://") && !trimmed.startsWith("https://")) {
            trimmed = "http://$trimmed"
        }
        return trimmed
    }

    fun getOrCreateDeviceId(): String {
        val existing = prefs.getString("device_id", null)
        if (!existing.isNullOrBlank()) return existing
        val created = UUID.randomUUID().toString()
        prefs.edit().putString("device_id", created).apply()
        return created
    }

    suspend fun checkHealth(server: DockerServerEntry): Result<Pair<String, List<String>>> = withContext(Dispatchers.IO) {
        runCatching {
            val req = Request.Builder()
                .url("${server.serverUrl}/health")
                .addHeader("X-Device-Id", getOrCreateDeviceId())
                .addHeader("X-Device-Name", android.os.Build.MODEL ?: "Android Device")
                .addHeader("X-Device-Platform", "android")
                .get()
                .build()
            client.newCall(req).execute().use { resp ->
                if (!resp.isSuccessful) error("HTTP ${resp.code}")
                val body = resp.body?.string() ?: "{}"
                val obj = JSONObject(body)
                val ver = obj.optString("version", "1.0.0")
                val profArr = obj.optJSONArray("profiles")
                val profs = buildList {
                    if (profArr != null) {
                        for (i in 0 until profArr.length()) add(profArr.getString(i))
                    }
                }
                ver to (profs.ifEmpty { server.enabledProfiles })
            }
        }
    }

    suspend fun pairDevice(server: DockerServerEntry, deviceId: String): Result<Boolean> = withContext(Dispatchers.IO) {
        runCatching {
            val payload = JSONObject().apply {
                put("deviceId", deviceId)
                put("deviceName", "Android Device")
                put("platform", "android")
                put("pairingToken", server.pairingToken)
            }.toString()
            val req = Request.Builder()
                .url("${server.serverUrl}/api/v1/devices/pair")
                .post(payload.toRequestBody("application/json; charset=utf-8".toMediaType()))
                .build()
            client.newCall(req).execute().use { resp ->
                if (!resp.isSuccessful) error("Pairing rejected (HTTP ${resp.code})")
                true
            }
        }
    }

    suspend fun syncAll(server: DockerServerEntry, db: com.aegis.platform.database.LocalDatabase): Result<Int> = withContext(Dispatchers.IO) {
        runCatching {
            val events = db.pendingSyncEvents()
            if (events.isNotEmpty()) {
                val pushJson = json.encodeToString(events)
                val pushReq = Request.Builder()
                    .url("${server.serverUrl}/api/v1/sync/push")
                    .addHeader("X-Device-Id", getOrCreateDeviceId())
                    .post(pushJson.toRequestBody("application/json; charset=utf-8".toMediaType()))
                    .build()
                client.newCall(pushReq).execute().use { resp ->
                    if (!resp.isSuccessful) error("Sync push failed (HTTP ${resp.code})")
                    db.acknowledgeSyncEvents(events.map { it.eventId })
                }
            }
            val pullReq = Request.Builder().url("${server.serverUrl}/api/v1/sync/pull").get().build()
            var pulledCount = 0
            client.newCall(pullReq).execute().use { resp ->
                if (!resp.isSuccessful) error("Sync pull failed (HTTP ${resp.code})")
                val obj = JSONObject(resp.body?.string() ?: "{}")
                val items = obj.optJSONArray("items")
                if (items != null) {
                    for (i in 0 until items.length()) {
                        val item = items.getJSONObject(i)
                        db.applyPulledEntity(
                            entityType = item.getString("entityType"),
                            entityId = item.getString("entityId"),
                            payloadJson = item.getString("payloadJson"),
                            isTombstone = item.optBoolean("isTombstone", false)
                        )
                        pulledCount++
                    }
                }
            }
            pulledCount
        }
    }
}
