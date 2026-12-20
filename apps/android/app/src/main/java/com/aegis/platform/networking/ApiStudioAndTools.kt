package com.aegis.platform.networking

import com.aegis.platform.security.CryptoEngine
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONArray
import org.json.JSONObject
import java.util.Base64
import java.util.UUID
import java.util.concurrent.TimeUnit

data class SubnetInfo(
    val network: String,
    val broadcast: String,
    val netmask: String,
    val firstUsable: String,
    val lastUsable: String,
    val usableHosts: Long
)

object ItToolsEngine {
    fun hashes(input: String): Map<String, String> {
        val bytes = input.encodeToByteArray()
        return linkedMapOf(
            "MD5" to CryptoEngine.digestHex("MD5", bytes),
            "SHA-1" to CryptoEngine.digestHex("SHA-1", bytes),
            "SHA-256" to CryptoEngine.digestHex("SHA-256", bytes),
            "SHA-512" to CryptoEngine.digestHex("SHA-512", bytes)
        )
    }

    fun generateUuids(count: Int = 5): List<String> = List(count.coerceIn(1, 50)) { UUID.randomUUID().toString() }

    fun base64Encode(input: String): String = Base64.getEncoder().encodeToString(input.encodeToByteArray())

    fun base64Decode(input: String): String? = runCatching {
        Base64.getDecoder().decode(input.trim()).decodeToString()
    }.getOrNull()

    fun prettyJson(input: String): String? = runCatching {
        val trimmed = input.trim()
        when {
            trimmed.startsWith("{") -> JSONObject(trimmed).toString(2)
            trimmed.startsWith("[") -> JSONArray(trimmed).toString(2)
            else -> null
        }
    }.getOrNull()

    fun calculateIpv4Subnet(cidr: String): SubnetInfo? {
        val parts = cidr.trim().split("/")
        if (parts.size != 2) return null
        val prefix = parts[1].toIntOrNull() ?: return null
        if (prefix !in 0..32) return null
        val octets = parts[0].split(".").mapNotNull { it.toLongOrNull() }
        if (octets.size != 4 || octets.any { it !in 0..255 }) return null

        val ip = (octets[0] shl 24) or (octets[1] shl 16) or (octets[2] shl 8) or octets[3]
        val mask = if (prefix == 0) 0L else (0xFFFFFFFFL shl (32 - prefix)) and 0xFFFFFFFFL
        val network = ip and mask
        val broadcast = network or (mask.inv() and 0xFFFFFFFFL)

        fun toIp(v: Long): String = "${(v shr 24) and 0xFF}.${(v shr 16) and 0xFF}.${(v shr 8) and 0xFF}.${v and 0xFF}"

        val total = broadcast - network + 1
        val usable = if (prefix >= 31) total else (total - 2).coerceAtLeast(0)
        val first = if (prefix >= 31) network else network + 1
        val last = if (prefix >= 31) broadcast else broadcast - 1
        return SubnetInfo(toIp(network), toIp(broadcast), toIp(mask), toIp(first), toIp(last), usable)
    }

    fun regexMatches(pattern: String, text: String): List<String> = runCatching {
        Regex(pattern).findAll(text).map { it.value }.toList()
    }.getOrElse { emptyList() }
}

data class ApiAssertion(val target: String, val expected: String)
data class ApiAssertionResult(val description: String, val passed: Boolean, val actual: String)

data class ApiRequestSpec(
    val method: String = "GET",
    val url: String = "https://httpbin.org/get",
    val headers: Map<String, String> = mapOf("Accept" to "application/json"),
    val body: String = "",
    val assertions: List<ApiAssertion> = listOf(ApiAssertion("status", "200"))
)

data class ApiResponseSnapshot(
    val statusCode: Int,
    val body: String,
    val durationMs: Long,
    val assertions: List<ApiAssertionResult>,
    val error: String? = null
)

object ApiStudioEngine {
    private val client = OkHttpClient.Builder()
        .connectTimeout(15, TimeUnit.SECONDS)
        .readTimeout(20, TimeUnit.SECONDS)
        .build()

    suspend fun execute(spec: ApiRequestSpec): ApiResponseSnapshot = withContext(Dispatchers.IO) {
        val url = spec.url.trim()
        if (!url.startsWith("http://") && !url.startsWith("https://")) {
            return@withContext ApiResponseSnapshot(0, "", 0, emptyList(), "Invalid HTTP/HTTPS URL")
        }
        val builder = Request.Builder().url(url)
        spec.headers.forEach { (k, v) -> if (k.isNotBlank()) builder.addHeader(k, v) }
        val upperMethod = spec.method.uppercase()
        val reqBody = if (upperMethod !in listOf("GET", "HEAD")) {
            spec.body.toRequestBody("application/json; charset=utf-8".toMediaType())
        } else null
        builder.method(upperMethod, reqBody)

        val start = System.currentTimeMillis()
        runCatching {
            client.newCall(builder.build()).execute().use { resp ->
                val elapsed = System.currentTimeMillis() - start
                val raw = resp.body?.string() ?: ""
                val pretty = ItToolsEngine.prettyJson(raw) ?: raw
                val results = evaluateAssertions(spec.assertions, resp.code, elapsed, raw)
                ApiResponseSnapshot(resp.code, pretty, elapsed, results)
            }
        }.getOrElse { ex ->
            ApiResponseSnapshot(0, "", System.currentTimeMillis() - start, emptyList(), ex.message)
        }
    }

    fun evaluateAssertions(assertions: List<ApiAssertion>, status: Int, durationMs: Long, body: String): List<ApiAssertionResult> {
        return assertions.map { a ->
            when (a.target) {
                "status" -> ApiAssertionResult("Status == ${a.expected}", status.toString() == a.expected.trim(), status.toString())
                "latency_ms" -> {
                    val maxMs = a.expected.toLongOrNull() ?: 1000L
                    ApiAssertionResult("Latency <= ${maxMs}ms", durationMs <= maxMs, "${durationMs}ms")
                }
                "body_contains" -> {
                    val ok = body.contains(a.expected, ignoreCase = true)
                    ApiAssertionResult("Body contains '${a.expected}'", ok, if (ok) "Found" else "Not found")
                }
                else -> ApiAssertionResult("Unknown rule", false, "Unsupported")
            }
        }
    }
}
