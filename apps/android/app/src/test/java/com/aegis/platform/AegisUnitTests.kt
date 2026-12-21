package com.aegis.platform

import com.aegis.platform.networking.ApiAssertion
import com.aegis.platform.networking.ApiStudioEngine
import com.aegis.platform.networking.ItToolsEngine
import com.aegis.platform.security.AuthenticatorImporter
import com.aegis.platform.security.CryptoEngine
import com.aegis.platform.security.IsolatedVaultStore
import com.aegis.platform.security.KdbxImporter
import com.aegis.platform.security.OtpAccount
import com.aegis.platform.security.TotpGenerator
import com.aegis.platform.security.VaultRecord
import org.junit.Assert.*
import org.junit.Test
import java.nio.file.Files

class AegisUnitTests {
    @Test
    fun aesGcmRoundTrip() {
        val salt = CryptoEngine.randomBytes(16)
        val key = CryptoEngine.deriveKeyPBKDF2("StrongPass!23", salt, iterations = 10_000)
        val plain = "Aegis SecOps secret".encodeToByteArray()
        val enc = CryptoEngine.encryptAesGcm(plain, key)
        val dec = CryptoEngine.decryptAesGcm(enc, key)
        assertArrayEquals(plain, dec)
    }

    @Test
    fun rfc6238TotpVector() {
        val account = OtpAccount(
            issuer = "RFC",
            accountName = "test",
            secretBase32 = "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ",
            digits = 8,
            period = 30,
            algorithm = "SHA1"
        )
        assertEquals("94287082", TotpGenerator.generateCode(account, 59L))
    }

    @Test
    fun isolatedVaultLifecycle() {
        val tmpDir = Files.createTempDirectory("aegis-vault-test").toFile()
        val vaultFile = java.io.File(tmpDir, "vault.aegisenc")
        val store = IsolatedVaultStore(vaultFile)
        store.createOrUnlock("Master#99")
        store.addRecord(VaultRecord(title = "Proxmox", username = "root", password = "secret"))
        store.lock()
        assertFalse(store.isUnlocked)
        store.createOrUnlock("Master#99")
        assertTrue(store.isUnlocked)
        assertEquals("Proxmox", store.records.first().title)
        tmpDir.deleteRecursively()
    }

    @Test
    fun itToolsSubnetAndHashes() {
        val subnet = ItToolsEngine.calculateIpv4Subnet("192.168.10.42/24")
        assertNotNull(subnet)
        assertEquals("192.168.10.0", subnet?.network)
        assertEquals("192.168.10.255", subnet?.broadcast)
        assertEquals(254L, subnet?.usableHosts)
        assertEquals(
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
            ItToolsEngine.hashes("abc")["SHA-256"]
        )
    }

    @Test
    fun apiStudioAssertions() {
        val results = ApiStudioEngine.evaluateAssertions(
            listOf(ApiAssertion("status", "200"), ApiAssertion("body_contains", "ok")),
            status = 200,
            durationMs = 40L,
            body = """{"ok":true}"""
        )
        assertTrue(results.all { it.passed })
    }

    @Test
    fun twoFaAndKeePassImporters() {
        val twoFas = """{"services":[{"name":"GitHub","secret":"JBSWY3DPEHPK3PXP","otp":{"issuer":"GitHub","account":"alice"}}]}"""
        val parsed2Fas = AuthenticatorImporter.importFromFileBytes(twoFas.encodeToByteArray())
        assertEquals(1, parsed2Fas.size)
        assertEquals("GitHub", parsed2Fas.first().issuer)

        val xml = """<KeePassFile><Root><Group><Entry><String><Key>Title</Key><Value>DB</Value></String><String><Key>UserName</Key><Value>root</Value></String><String><Key>Password</Key><Value>pass123</Value></String></Entry></Group></Root></KeePassFile>"""
        val kdbRecords = KdbxImporter.importData(xml.encodeToByteArray(), "")
        assertEquals(1, kdbRecords.size)
        assertEquals("DB", kdbRecords.first().title)

        // Encrypted .2fas backup round-trip
        val salt = "1234567890abcdef".encodeToByteArray()
        val iv = "1234567890ab".encodeToByteArray()
        val spec = javax.crypto.spec.PBEKeySpec("backup-pass".toCharArray(), salt, 10_000, 256)
        val keyBytes = javax.crypto.SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).encoded
        val cipher = javax.crypto.Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(javax.crypto.Cipher.ENCRYPT_MODE, javax.crypto.spec.SecretKeySpec(keyBytes, "AES"), javax.crypto.spec.GCMParameterSpec(128, iv))
        val plainServices = """[{"name":"GitLab","secret":"JBSWY3DPEHPK3PXP","otp":{"issuer":"GitLab","account":"dev"}}]""".encodeToByteArray()
        val cipherAndTag = cipher.doFinal(plainServices)
        val b64 = java.util.Base64.getEncoder()
        val encStr = "${b64.encodeToString(cipherAndTag)}:${b64.encodeToString(salt)}:${b64.encodeToString(iv)}"
        val encJson = """{"services":[],"servicesEncrypted":"$encStr"}""".encodeToByteArray()
        assertTrue(AuthenticatorImporter.isEncrypted2Fas(encJson))
        val dec2Fas = AuthenticatorImporter.importEncrypted2Fas(encJson, "backup-pass")
        assertEquals(1, dec2Fas.size)
        assertEquals("GitLab", dec2Fas.first().issuer)
    }
}
