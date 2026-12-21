package com.aegis.platform.security

import android.net.Uri
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.intOrNull
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import java.io.ByteArrayInputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.security.MessageDigest
import java.util.Base64
import java.util.zip.GZIPInputStream
import javax.crypto.Cipher
import javax.crypto.spec.IvParameterSpec
import javax.crypto.spec.SecretKeySpec

object AuthenticatorImporter {
    private const val BASE32 = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"

    fun encodeBase32(bytes: ByteArray): String {
        val sb = StringBuilder()
        var buffer = 0
        var bitsLeft = 0
        for (b in bytes) {
            buffer = (buffer shl 8) or (b.toInt() and 0xFF)
            bitsLeft += 8
            while (bitsLeft >= 5) {
                sb.append(BASE32[(buffer shr (bitsLeft - 5)) and 0x1F])
                bitsLeft -= 5
            }
        }
        if (bitsLeft > 0) {
            sb.append(BASE32[(buffer shl (5 - bitsLeft)) and 0x1F])
        }
        return sb.toString()
    }

    fun parseOtpAuthUri(uriString: String): OtpAccount? {
        val uri = runCatching { Uri.parse(uriString.trim()) }.getOrNull() ?: return null
        if (!uri.scheme.equals("otpauth", ignoreCase = true)) return null
        val secret = uri.getQueryParameter("secret") ?: return null
        if (TotpGenerator.decodeBase32(secret) == null) return null

        val rawLabel = uri.path?.trim('/') ?: ""
        val parts = rawLabel.split(":", limit = 2)
        var issuer = if (parts.size == 2) parts[0] else ""
        val account = if (parts.size == 2) parts[1] else rawLabel
        uri.getQueryParameter("issuer")?.takeIf { it.isNotBlank() }?.let { issuer = it }

        val algo = (uri.getQueryParameter("algorithm") ?: "SHA1").uppercase()
        val digits = uri.getQueryParameter("digits")?.toIntOrNull() ?: 6
        val period = uri.getQueryParameter("period")?.toIntOrNull() ?: 30

        return OtpAccount(
            issuer = issuer.ifBlank { "Authenticator" },
            accountName = account.ifBlank { "Account" },
            secretBase32 = secret,
            digits = digits,
            period = period,
            algorithm = algo
        )
    }

    fun parseGoogleMigrationUri(uriString: String): List<OtpAccount> {
        val trimmed = uriString.trim()
        if (!trimmed.startsWith("otpauth-migration://", ignoreCase = true)) return emptyList()
        val dataParam = Uri.parse(trimmed).getQueryParameter("data") ?: return emptyList()
        val b64 = dataParam.replace('-', '+').replace('_', '/')
        val padded = b64 + "=".repeat((4 - b64.length % 4) % 4)
        val bytes = runCatching { Base64.getDecoder().decode(padded) }.getOrNull() ?: return emptyList()
        return decodeMigrationPayload(bytes)
    }

    private fun decodeMigrationPayload(bytes: ByteArray): List<OtpAccount> {
        val out = mutableListOf<OtpAccount>()
        var i = 0
        while (i < bytes.size) {
            val (tag, next) = readVarint(bytes, i)
            i = next
            val fieldNum = (tag ushr 3).toInt()
            val wireType = (tag and 0x07).toInt()
            if (wireType == 2) {
                val (len, start) = readVarint(bytes, i)
                val end = (start + len.toInt()).coerceAtMost(bytes.size)
                val slice = bytes.copyOfRange(start, end)
                i = end
                if (fieldNum == 1) decodeOtpParams(slice)?.let { out.add(it) }
            } else if (wireType == 0) {
                i = readVarint(bytes, i).second
            } else break
        }
        return out
    }

    private fun decodeOtpParams(bytes: ByteArray): OtpAccount? {
        var secret = ByteArray(0)
        var name = ""
        var issuer = ""
        var algo = "SHA1"
        var digits = 6
        var i = 0
        while (i < bytes.size) {
            val (tag, next) = readVarint(bytes, i)
            i = next
            val fieldNum = (tag ushr 3).toInt()
            val wireType = (tag and 0x07).toInt()
            if (wireType == 2) {
                val (len, start) = readVarint(bytes, i)
                val end = (start + len.toInt()).coerceAtMost(bytes.size)
                val slice = bytes.copyOfRange(start, end)
                i = end
                when (fieldNum) {
                    1 -> secret = slice
                    2 -> name = slice.decodeToString()
                    3 -> issuer = slice.decodeToString()
                }
            } else if (wireType == 0) {
                val (v, n) = readVarint(bytes, i)
                i = n
                when (fieldNum) {
                    4 -> algo = when (v) { 2L -> "SHA256"; 3L -> "SHA512"; else -> "SHA1" }
                    5 -> digits = if (v == 2L) 8 else 6
                }
            } else break
        }
        if (secret.isEmpty()) return null
        if (issuer.isEmpty() && name.contains(":")) {
            val parts = name.split(":", limit = 2)
            issuer = parts[0]
            name = parts[1]
        }
        return OtpAccount(
            issuer = issuer.ifBlank { "Google Auth" },
            accountName = name.ifBlank { "Account" },
            secretBase32 = encodeBase32(secret),
            digits = digits,
            algorithm = algo
        )
    }

    private fun readVarint(bytes: ByteArray, start: Int): Pair<Long, Int> {
        var result = 0L
        var shift = 0
        var i = start
        while (i < bytes.size) {
            val b = bytes[i].toLong() and 0xFF
            i++
            result = result or ((b and 0x7F) shl shift)
            if ((b and 0x80) == 0L) break
            shift += 7
        }
        return result to i
    }

    fun importFromFileBytes(bytes: ByteArray): List<OtpAccount> {
        val text = bytes.decodeToString().trim()
        runCatching {
            val obj = Json.parseToJsonElement(text).jsonObject
            obj["services"]?.jsonArray?.let { arr ->
                val list = mutableListOf<OtpAccount>()
                for (el in arr) {
                    val s = el.jsonObject
                    val sec = s["secret"]?.jsonPrimitive?.content.orEmpty()
                    if (TotpGenerator.decodeBase32(sec) != null) {
                        val otp = s["otp"]?.jsonObject
                        list.add(
                            OtpAccount(
                                issuer = otp?.get("issuer")?.jsonPrimitive?.content?.takeIf { it.isNotBlank() }
                                    ?: s["name"]?.jsonPrimitive?.content ?: "2FAS",
                                accountName = otp?.get("account")?.jsonPrimitive?.content?.takeIf { it.isNotBlank() } ?: "Account",
                                secretBase32 = sec,
                                digits = otp?.get("digits")?.jsonPrimitive?.intOrNull ?: 6,
                                period = otp?.get("period")?.jsonPrimitive?.intOrNull ?: 30,
                                algorithm = (otp?.get("algorithm")?.jsonPrimitive?.content ?: "SHA1").uppercase()
                            )
                        )
                    }
                }
                if (list.isNotEmpty()) return list
            }
            obj["accounts"]?.jsonArray?.let { arr ->
                val list = mutableListOf<OtpAccount>()
                for (el in arr) {
                    val a = el.jsonObject
                    val sec = a["secret"]?.jsonPrimitive?.content?.takeIf { it.isNotBlank() }
                        ?: a["secretKey"]?.jsonPrimitive?.content.orEmpty()
                    if (TotpGenerator.decodeBase32(sec) != null) {
                        list.add(
                            OtpAccount(
                                issuer = a["issuer"]?.jsonPrimitive?.content?.takeIf { it.isNotBlank() }
                                    ?: a["name"]?.jsonPrimitive?.content ?: "Microsoft Auth",
                                accountName = a["accountName"]?.jsonPrimitive?.content?.takeIf { it.isNotBlank() }
                                    ?: a["username"]?.jsonPrimitive?.content ?: "Account",
                                secretBase32 = sec
                            )
                        )
                    }
                }
                if (list.isNotEmpty()) return list
            }
        }

        val results = mutableListOf<OtpAccount>()
        for (line in text.lines()) {
            val l = line.trim()
            if (l.isEmpty()) continue
            when {
                l.startsWith("otpauth-migration://", ignoreCase = true) -> results.addAll(parseGoogleMigrationUri(l))
                l.startsWith("otpauth://", ignoreCase = true) -> parseOtpAuthUri(l)?.let { results.add(it) }
                else -> {
                    val cols = l.split(",").map { it.trim() }
                    if (cols.size >= 3 && TotpGenerator.decodeBase32(cols[2]) != null) {
                        results.add(OtpAccount(issuer = cols[0], accountName = cols[1], secretBase32 = cols[2]))
                    }
                }
            }
        }
        return results
    }
}

object KdbxImporter {
    private const val SIG1 = 0x9AA2D903.toInt()
    private const val SIG2 = 0xB54BFB67.toInt()

    fun importData(bytes: ByteArray, masterPassword: String): List<VaultRecord> {
        val textProbe = runCatching { bytes.decodeToString() }.getOrNull()
        if (textProbe != null && textProbe.contains("<KeePassFile>")) {
            return parseKeePassXml(textProbe)
        }

        require(bytes.size >= 12) { "Invalid KDBX file" }
        val bb = ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN)
        val s1 = bb.getInt(0)
        val s2 = bb.getInt(4)
        require(s1 == SIG1 && s2 == SIG2) { "Not a KeePass (.kdbx) file" }
        val major = bb.getShort(10).toInt()
        require(major == 3) { "Unsupported KDBX version $major. Use KDBX 3.x or KeePass XML." }

        var offset = 12
        var compression = 1
        var masterSeed = ByteArray(0)
        var transformSeed = ByteArray(0)
        var transformRounds = 6000L
        var iv = ByteArray(0)
        var streamStart = ByteArray(0)

        while (offset + 3 <= bytes.size) {
            val fieldId = bytes[offset].toInt() and 0xFF
            val len = bb.getShort(offset + 1).toInt() and 0xFFFF
            offset += 3
            val fieldData = bytes.copyOfRange(offset, (offset + len).coerceAtMost(bytes.size))
            offset += len
            when (fieldId) {
                0 -> break
                3 -> if (fieldData.size >= 4) compression = ByteBuffer.wrap(fieldData).order(ByteOrder.LITTLE_ENDIAN).getInt(0)
                4 -> masterSeed = fieldData
                5 -> transformSeed = fieldData
                6 -> if (fieldData.size >= 8) transformRounds = ByteBuffer.wrap(fieldData).order(ByteOrder.LITTLE_ENDIAN).getLong(0)
                7 -> iv = fieldData
                9 -> streamStart = fieldData
            }
        }

        val payload = bytes.copyOfRange(offset, bytes.size)
        val sha = MessageDigest.getInstance("SHA-256")
        val passHash = sha.digest(masterPassword.encodeToByteArray())
        var transformed = sha.digest(passHash)

        val ecb = Cipher.getInstance("AES/ECB/NoPadding")
        ecb.init(Cipher.ENCRYPT_MODE, SecretKeySpec(transformSeed, "AES"))
        repeat(transformRounds.toInt()) {
            transformed = ecb.doFinal(transformed)
        }
        transformed = sha.digest(transformed)
        val finalKey = sha.digest(masterSeed + transformed)

        val cbc = Cipher.getInstance("AES/CBC/PKCS5Padding")
        cbc.init(Cipher.DECRYPT_MODE, SecretKeySpec(finalKey, "AES"), IvParameterSpec(iv))
        val decrypted = cbc.doFinal(payload)
        require(decrypted.size > 32 && decrypted.copyOfRange(0, 32).contentEquals(streamStart)) {
            "Wrong KeePass master password"
        }

        val inner = unpackHashedBlocks(decrypted.copyOfRange(32, decrypted.size))
        val xmlBytes = if (compression == 1) {
            GZIPInputStream(ByteArrayInputStream(inner)).readBytes()
        } else inner
        return parseKeePassXml(xmlBytes.decodeToString())
    }

    private fun unpackHashedBlocks(data: ByteArray): ByteArray {
        val out = java.io.ByteArrayOutputStream()
        val bb = ByteBuffer.wrap(data).order(ByteOrder.LITTLE_ENDIAN)
        var offset = 0
        while (offset + 40 <= data.size) {
            val size = bb.getInt(offset + 36)
            offset += 40
            if (size == 0) break
            out.write(data, offset, size)
            offset += size
        }
        return out.toByteArray()
    }

    fun parseKeePassXml(xml: String): List<VaultRecord> {
        val records = mutableListOf<VaultRecord>()
        val entryBlocks = xml.split("<Entry>").drop(1)
        for (block in entryBlocks) {
            val end = block.indexOf("</Entry>")
            if (end < 0) continue
            val entry = block.substring(0, end)
            val fields = mutableMapOf<String, String>()
            for (part in entry.split("<String>").drop(1)) {
                val kStart = part.indexOf("<Key>")
                val kEnd = part.indexOf("</Key>")
                if (kStart < 0 || kEnd < 0) continue
                val key = part.substring(kStart + 5, kEnd)
                val vTag = part.indexOf("<Value")
                val vClose = if (vTag >= 0) part.indexOf(">", vTag) else -1
                val vEnd = part.indexOf("</Value>")
                if (vClose >= 0 && vEnd > vClose) {
                    fields[key] = part.substring(vClose + 1, vEnd)
                        .replace("&amp;", "&")
                        .replace("&lt;", "<")
                        .replace("&gt;", ">")
                }
            }
            val title = fields["Title"].orEmpty()
            val user = fields["UserName"].orEmpty()
            val pass = fields["Password"].orEmpty()
            if (title.isNotEmpty() || user.isNotEmpty() || pass.isNotEmpty()) {
                records.add(
                    VaultRecord(
                        title = title.ifBlank { "KeePass Entry" },
                        username = user,
                        password = pass,
                        url = fields["URL"].orEmpty(),
                        notes = fields["Notes"].orEmpty()
                    )
                )
            }
        }
        return records
    }
}
