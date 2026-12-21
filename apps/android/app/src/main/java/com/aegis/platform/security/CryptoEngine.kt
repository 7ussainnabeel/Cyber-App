package com.aegis.platform.security

import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import java.io.File
import java.nio.ByteBuffer
import java.security.MessageDigest
import java.security.SecureRandom
import java.util.Base64
import java.util.UUID
import javax.crypto.Cipher
import javax.crypto.Mac
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.PBEKeySpec
import javax.crypto.spec.SecretKeySpec
import kotlin.math.log2
import kotlin.math.pow

object CryptoEngine {
    private val rng = SecureRandom()

    fun randomBytes(count: Int): ByteArray = ByteArray(count).also { rng.nextBytes(it) }

    fun deriveKeyPBKDF2(password: String, salt: ByteArray, iterations: Int = 100_000): SecretKeySpec {
        val spec = PBEKeySpec(password.toCharArray(), salt, iterations, 256)
        val factory = SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256")
        val bytes = factory.generateSecret(spec).encoded
        return SecretKeySpec(bytes, "AES")
    }

    fun encryptAesGcm(plaintext: ByteArray, key: SecretKeySpec): ByteArray {
        val iv = randomBytes(12)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key, GCMParameterSpec(128, iv))
        val ciphertext = cipher.doFinal(plaintext)
        return iv + ciphertext
    }

    fun decryptAesGcm(combined: ByteArray, key: SecretKeySpec): ByteArray {
        require(combined.size > 12) { "Invalid ciphertext" }
        val iv = combined.copyOfRange(0, 12)
        val ciphertext = combined.copyOfRange(12, combined.size)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(128, iv))
        return cipher.doFinal(ciphertext)
    }

    fun digestHex(algorithm: String, data: ByteArray): String {
        val md = MessageDigest.getInstance(algorithm)
        return md.digest(data).joinToString("") { "%02x".format(it) }
    }

    fun generatePassword(length: Int = 20): String {
        val pool = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789!@#\$%^&*()-_=+[]"
        return buildString {
            repeat(length.coerceAtLeast(8)) {
                append(pool[rng.nextInt(pool.length)])
            }
        }
    }

    fun passwordStrength(password: String): Pair<Int, String> {
        if (password.isEmpty()) return 0 to "Empty"
        var charset = 0
        if (password.any { it.isLowerCase() }) charset += 26
        if (password.any { it.isUpperCase() }) charset += 26
        if (password.any { it.isDigit() }) charset += 10
        if (password.any { !it.isLetterOrDigit() }) charset += 32
        val entropy = password.length * log2(charset.coerceAtLeast(1).toDouble())
        return when {
            entropy < 35 -> 1 to "Weak"
            entropy < 55 -> 2 to "Fair"
            entropy < 75 -> 3 to "Good"
            entropy < 95 -> 4 to "Strong"
            else -> 5 to "Very Strong"
        }
    }
}

@Serializable
data class OtpAccount(
    val id: String = UUID.randomUUID().toString(),
    val issuer: String,
    val accountName: String,
    val secretBase32: String,
    val digits: Int = 6,
    val period: Int = 30,
    val algorithm: String = "SHA1"
)

object TotpGenerator {
    private const val ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"

    fun decodeBase32(input: String): ByteArray? {
        val cleaned = input.uppercase().replace("=", "").replace(" ", "").replace("-", "")
        if (cleaned.isEmpty()) return null
        var buffer = 0
        var bitsLeft = 0
        val out = ArrayList<Byte>()
        for (ch in cleaned) {
            val idx = ALPHABET.indexOf(ch)
            if (idx < 0) return null
            buffer = (buffer shl 5) or idx
            bitsLeft += 5
            if (bitsLeft >= 8) {
                out.add(((buffer shr (bitsLeft - 8)) and 0xFF).toByte())
                bitsLeft -= 8
            }
        }
        return out.toByteArray()
    }

    fun generateCode(account: OtpAccount, epochSeconds: Long = System.currentTimeMillis() / 1000L): String {
        val keyBytes = decodeBase32(account.secretBase32) ?: return "------"
        if (keyBytes.isEmpty()) return "------"
        val counter = epochSeconds / account.period.coerceAtLeast(1)
        val counterBytes = ByteBuffer.allocate(8).putLong(counter).array()
        val hmacAlgo = when (account.algorithm.uppercase()) {
            "SHA256" -> "HmacSHA256"
            "SHA512" -> "HmacSHA512"
            else -> "HmacSHA1"
        }
        val mac = Mac.getInstance(hmacAlgo)
        mac.init(SecretKeySpec(keyBytes, hmacAlgo))
        val hash = mac.doFinal(counterBytes)
        val offset = hash.last().toInt() and 0x0F
        val binary = ((hash[offset].toInt() and 0x7F) shl 24) or
            ((hash[offset + 1].toInt() and 0xFF) shl 16) or
            ((hash[offset + 2].toInt() and 0xFF) shl 8) or
            (hash[offset + 3].toInt() and 0xFF)
        val digits = account.digits.coerceIn(6, 8)
        val otp = binary % 10.0.pow(digits.toDouble()).toInt()
        return otp.toString().padStart(digits, '0')
    }

    fun secondsRemaining(period: Int = 30, epochSeconds: Long = System.currentTimeMillis() / 1000L): Int {
        val p = period.coerceAtLeast(1)
        return (p - (epochSeconds % p)).toInt()
    }
}

@Serializable
data class VaultRecord(
    val id: String = UUID.randomUUID().toString(),
    val title: String,
    val username: String = "",
    val password: String = "",
    val url: String = "",
    val notes: String = ""
)

@Serializable
private data class EncryptedVaultEnvelope(
    val version: Int,
    val saltBase64: String,
    val cipherBase64: String
)

class IsolatedVaultStore(private val file: File) {
    private var cachedKey: SecretKeySpec? = null
    private var cachedSalt: ByteArray? = null
    var records: List<VaultRecord> = emptyList()
        private set

    val isUnlocked: Boolean get() = cachedKey != null
    val exists: Boolean get() = file.exists()

    fun createOrUnlock(masterPassword: String) {
        if (!file.exists()) {
            val salt = CryptoEngine.randomBytes(32)
            val key = CryptoEngine.deriveKeyPBKDF2(masterPassword, salt)
            cachedSalt = salt
            cachedKey = key
            records = emptyList()
            save()
            return
        }
        val env = Json.decodeFromString<EncryptedVaultEnvelope>(file.readText())
        val salt = Base64.getDecoder().decode(env.saltBase64)
        val cipher = Base64.getDecoder().decode(env.cipherBase64)
        val key = CryptoEngine.deriveKeyPBKDF2(masterPassword, salt)
        val plain = CryptoEngine.decryptAesGcm(cipher, key)
        records = Json.decodeFromString(plain.decodeToString())
        cachedSalt = salt
        cachedKey = key
    }

    fun lock() {
        cachedKey = null
        cachedSalt = null
        records = emptyList()
    }

    fun addRecord(record: VaultRecord) {
        check(isUnlocked) { "Vault is locked" }
        records = records + record
        save()
    }

    fun updateRecord(record: VaultRecord) {
        check(isUnlocked) { "Vault is locked" }
        records = records.map { if (it.id == record.id) record else it }
        save()
    }

    fun deleteRecord(id: String) {
        check(isUnlocked) { "Vault is locked" }
        records = records.filterNot { it.id == id }
        save()
    }

    private fun save() {
        val key = cachedKey ?: error("Vault locked")
        val salt = cachedSalt ?: error("Vault locked")
        val plain = Json.encodeToString(records).encodeToByteArray()
        val cipher = CryptoEngine.encryptAesGcm(plain, key)
        val env = EncryptedVaultEnvelope(
            version = 1,
            saltBase64 = Base64.getEncoder().encodeToString(salt),
            cipherBase64 = Base64.getEncoder().encodeToString(cipher)
        )
        file.parentFile?.mkdirs()
        file.writeText(Json.encodeToString(env))
    }
}
