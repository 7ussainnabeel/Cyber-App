import XCTest
import CryptoKit
@testable import AegisCore
@testable import AegisSecurity
@testable import AegisPersistence
@testable import AegisNetworking
@testable import AegisHardware
@testable import AegisFeatures

final class AegisPlatformTests: XCTestCase {
    func testCryptoAESGCMRoundTrip() throws {
        let engine = CryptoEngine()
        let salt = engine.randomBytes(count: 16)
        let key = try engine.deriveKeyPBKDF2(password: "AegisStrongPass!23", salt: salt, iterations: 10_000)
        let plaintext = Data("Top secret security finding".utf8)
        let cipher = try engine.encryptAESGCM(plaintext: plaintext, key: key)
        XCTAssertNotEqual(cipher, plaintext)
        let decrypted = try engine.decryptAESGCM(combined: cipher, key: key)
        XCTAssertEqual(decrypted, plaintext)
    }

    func testRFC6238TOTPGenerationAndURI() {
        // RFC 6238 SHA1 test vector: secret "12345678901234567890" -> Base32 "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ"
        let account = OTPAccount(
            issuer: "RFC",
            accountName: "test",
            type: .totp,
            algorithm: .sha1,
            digits: 8,
            period: 30,
            secretBase32: "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ"
        )
        let code = TOTPGenerator.generateCode(for: account, date: Date(timeIntervalSince1970: 59))
        XCTAssertEqual(code, "94287082")

        let parsed = TOTPGenerator.parseOTPAuthURI("otpauth://totp/GitHub:alice@example.com?secret=JBSWY3DPEHPK3PXP&issuer=GitHub&digits=6&period=30")
        XCTAssertNotNil(parsed)
        XCTAssertEqual(parsed?.issuer, "GitHub")
        XCTAssertEqual(parsed?.accountName, "alice@example.com")
    }

    func testIsolatedVaultLifecycle() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let vault = IsolatedVaultStore(directoryURL: tmpDir)
        try vault.createNewVault(masterPassword: "MasterPassword#99")
        try vault.addOrUpdate(VaultRecord(title: "Proxmox", username: "root", password: "weak"))
        XCTAssertEqual(vault.records.count, 1)
        XCTAssertEqual(vault.weakRecords().count, 1)

        vault.lock()
        XCTAssertFalse(vault.isUnlocked)
        XCTAssertThrowsError(try vault.unlock(masterPassword: "WrongPassword"))
        try vault.unlock(masterPassword: "MasterPassword#99")
        XCTAssertTrue(vault.isUnlocked)
        XCTAssertEqual(vault.records.first?.title, "Proxmox")
        try? FileManager.default.removeItem(at: tmpDir)
    }

    func testSQLitePersistenceSearchAndSyncQueue() throws {
        let tmpDB = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).sqlite").path
        let db = try LocalDatabase(path: tmpDB)
        let task = ProjectTask(projectName: "SecOps", title: "Harden SSHD", details: "Disable password auth", column: .inProgress, priority: .high)
        try db.upsert(task, entityType: "ProjectTask", title: task.title, searchText: "\(task.projectName) \(task.title) \(task.details)")

        let fetched = try db.fetchAll(ProjectTask.self, entityType: "ProjectTask")
        XCTAssertEqual(fetched.count, 1)
        XCTAssertEqual(fetched.first?.title, "Harden SSHD")

        let hits = try db.search(query: "SSHD")
        XCTAssertEqual(hits.count, 1)

        let pending = try db.pendingSyncEvents()
        XCTAssertEqual(pending.count, 1)
        try db.acknowledgeSyncEvents(pending.map(\.eventId))
        XCTAssertEqual(try db.pendingSyncEvents().count, 0)

        try db.tombstoneDelete(id: task.id, entityType: "ProjectTask")
        XCTAssertEqual(try db.fetchAll(ProjectTask.self, entityType: "ProjectTask").count, 0)
        try? FileManager.default.removeItem(atPath: tmpDB)
    }

    func testITToolsOfflineUtilities() {
        let sub = ITToolsEngine.calculateIPv4Subnet("192.168.10.42/24")
        XCTAssertEqual(sub?.networkAddress, "192.168.10.0")
        XCTAssertEqual(sub?.broadcastAddress, "192.168.10.255")
        XCTAssertEqual(sub?.usableHosts, 254)

        let b64 = ITToolsEngine.base64Encode("Aegis")
        XCTAssertEqual(ITToolsEngine.base64Decode(b64), "Aegis")

        let hashes = ITToolsEngine.hashes(for: "abc")
        XCTAssertEqual(hashes["SHA-256"], "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    }

    func testAPIStudioCurlAndAssertions() {
        let spec = APIStudioEngine.parseCurlCommand("curl -X POST -H 'Authorization: Bearer tok123' -d '{\"ok\":true}' https://api.example.com/v1/test")
        XCTAssertNotNil(spec)
        XCTAssertEqual(spec?.method, .POST)
        XCTAssertEqual(spec?.headers["Authorization"], "Bearer tok123")

        let results = APIStudioEngine.evaluateAssertions(
            [APIAssertion(target: "status", expected: "200"), APIAssertion(target: "body_contains", expected: "ok")],
            status: 200,
            durationMs: 45,
            headers: [:],
            body: "{\"ok\":true}"
        )
        XCTAssertTrue(results.allSatisfy(\.passed))
    }

    func testDiagramStudioDrawioXMLExport() {
        let doc = DiagramDocumentModel.sampleInfrastructure()
        let xml = doc.exportDrawioXML()
        XCTAssertTrue(xml.contains("<mxfile"))
        XCTAssertTrue(xml.contains("Edge Firewall"))
        XCTAssertTrue(xml.contains("Aegis Gateway"))
    }

    @MainActor
    func testBitChatWireEncryptionRoundTrip() throws {
        let mgr = BitChatBLEManager()
        let msg = BitChatMessage(senderPeerId: "peer-1", senderName: "NodeA", body: "Offline mesh ping")
        let wire = try mgr.encryptWirePayload(msg)
        let decoded = try mgr.decryptWirePayload(wire)
        XCTAssertEqual(decoded.body, "Offline mesh ping")
        XCTAssertEqual(decoded.senderName, "NodeA")
    }

    func test2FAImportersGoogle2FASMicrosoft() throws {
        // 1. 2FAS JSON
        let twoFasJSON = """
        {"services":[{"name":"GitHub","secret":"JBSWY3DPEHPK3PXP","otp":{"issuer":"GitHub","account":"alice","digits":6,"period":30,"algorithm":"SHA1","tokenType":"TOTP"}}]}
        """.data(using: .utf8)!
        let twoFas = try AuthenticatorImporter.importFromFileData(twoFasJSON)
        XCTAssertEqual(twoFas.count, 1)
        XCTAssertEqual(twoFas.first?.issuer, "GitHub")

        // 2. Microsoft / Generic JSON
        let msJSON = """
        {"accounts":[{"issuer":"Microsoft","accountName":"bob@outlook.com","secret":"JBSWY3DPEHPK3PXP"}]}
        """.data(using: .utf8)!
        let ms = try AuthenticatorImporter.importFromFileData(msJSON)
        XCTAssertEqual(ms.count, 1)
        XCTAssertEqual(ms.first?.accountName, "bob@outlook.com")

        // 3. Google Authenticator Protobuf migration URI
        // OtpParameters: secret="hello" (5 bytes), name="Alice", issuer="Google"
        let uri = "otpauth-migration://offline?data=ChYKBWhlbGxvEgVBbGljZRoGR29vZ2xl"
        let google = AuthenticatorImporter.parseGoogleMigrationURI(uri)
        XCTAssertEqual(google.count, 1)
        XCTAssertEqual(google.first?.issuer, "Google")
        XCTAssertEqual(google.first?.accountName, "Alice")

        // 4. Encrypted .2fas backup round-trip
        let salt = Data("1234567890abcdef".utf8)
        let iv = Data("1234567890ab".utf8)
        let key = try CryptoEngine().deriveKeyPBKDF2(password: "backup-pass", salt: salt, iterations: 10_000, keyByteCount: 32)
        let plainServices = Data(#"[{"name":"GitLab","secret":"JBSWY3DPEHPK3PXP","otp":{"issuer":"GitLab","account":"dev"}}]"#.utf8)
        let sealed = try CryptoEngine().encryptAESGCM(plaintext: plainServices, key: key)
        // sealed.combined = 12B nonce + ciphertext + 16B tag; 2FAS uses custom iv so test AES.GCM directly:
        _ = sealed
        let gcmBox = try CryptoKit.AES.GCM.seal(plainServices, using: key, nonce: CryptoKit.AES.GCM.Nonce(data: iv))
        let cipherAndTag = gcmBox.ciphertext + gcmBox.tag
        let encString = "\(cipherAndTag.base64EncodedString()):\(salt.base64EncodedString()):\(iv.base64EncodedString())"
        let enc2fas = Data("{\"services\":[],\"servicesEncrypted\":\"\(encString)\"}".utf8)
        XCTAssertTrue(AuthenticatorImporter.isEncrypted2FAS(enc2fas))
        let decrypted2fas = try AuthenticatorImporter.importEncrypted2FAS(enc2fas, password: "backup-pass")
        XCTAssertEqual(decrypted2fas.count, 1)
        XCTAssertEqual(decrypted2fas.first?.issuer, "GitLab")
    }

    func testKeePassXMLImport() throws {
        let xml = """
        <KeePassFile><Root><Group><Entry>
        <String><Key>Title</Key><Value>Server SSH</Value></String>
        <String><Key>UserName</Key><Value>admin</Value></String>
        <String><Key>Password</Key><Value>S3cr3t!</Value></String>
        <String><Key>URL</Key><Value>ssh://10.0.0.5</Value></String>
        </Entry></Group></Root></KeePassFile>
        """.data(using: .utf8)!
        let records = try KDBXImporter.importData(xml, masterPassword: "")
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records.first?.title, "Server SSH")
        XCTAssertEqual(records.first?.username, "admin")
        XCTAssertEqual(records.first?.password, "S3cr3t!")
    }
}
