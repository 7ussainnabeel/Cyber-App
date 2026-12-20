import Foundation
import CryptoKit
import Security
import LocalAuthentication

public enum VaultRecordType: String, Codable, CaseIterable, Sendable {
    case login = "Login"
    case secureNote = "Secure Note"
    case identity = "Identity"
    case payment = "Payment Card"
}

public struct VaultRecord: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var type: VaultRecordType
    public var title: String
    public var username: String
    public var password: String
    public var url: String
    public var notes: String
    public var folder: String
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        type: VaultRecordType = .login,
        title: String,
        username: String = "",
        password: String = "",
        url: String = "",
        notes: String = "",
        folder: String = "General",
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.type = type
        self.title = title
        self.username = username
        self.password = password
        self.url = url
        self.notes = notes
        self.folder = folder
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

private struct EncryptedVaultContainer: Codable {
    let version: Int
    let saltBase64: String
    let ciphertextBase64: String
}

public final class IsolatedVaultStore {
    private let fileURL: URL
    private let crypto = CryptoEngine()
    private var cachedKey: SymmetricKey?
    private var cachedSalt: Data?
    public private(set) var records: [VaultRecord] = []
    public var isUnlocked: Bool { cachedKey != nil }

    public init(directoryURL: URL? = nil) {
        let base = directoryURL ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("AegisVault", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        self.fileURL = base.appendingPathComponent("vault.aegisenc")
    }

    public var vaultExists: Bool {
        FileManager.default.fileExists(atPath: fileURL.path)
    }

    public func createNewVault(masterPassword: String) throws {
        let salt = crypto.randomBytes(count: 32)
        let key = try crypto.deriveKeyPBKDF2(password: masterPassword, salt: salt)
        self.cachedSalt = salt
        self.cachedKey = key
        self.records = []
        try save()
    }

    public func unlock(masterPassword: String) throws {
        if !vaultExists {
            try createNewVault(masterPassword: masterPassword)
            return
        }
        let data = try Data(contentsOf: fileURL)
        let container = try JSONDecoder().decode(EncryptedVaultContainer.self, from: data)
        guard let salt = Data(base64Encoded: container.saltBase64),
              let cipher = Data(base64Encoded: container.ciphertextBase64) else {
            throw CryptoError.decryptionFailed
        }
        let key = try crypto.deriveKeyPBKDF2(password: masterPassword, salt: salt)
        let plain = try crypto.decryptAESGCM(combined: cipher, key: key)
        self.records = try JSONDecoder().decode([VaultRecord].self, from: plain)
        self.cachedSalt = salt
        self.cachedKey = key
    }

    public func lock() {
        cachedKey = nil
        cachedSalt = nil
        records = []
    }

    public func addOrUpdate(_ record: VaultRecord) throws {
        guard isUnlocked else { throw CryptoError.decryptionFailed }
        if let idx = records.firstIndex(where: { $0.id == record.id }) {
            var updated = record
            updated.updatedAt = Date()
            records[idx] = updated
        } else {
            records.append(record)
        }
        try save()
    }

    public func delete(id: UUID) throws {
        guard isUnlocked else { throw CryptoError.decryptionFailed }
        records.removeAll { $0.id == id }
        try save()
    }

    public func duplicatePasswords() -> [String: [VaultRecord]] {
        let nonEmpty = records.filter { !$0.password.isEmpty }
        let grouped = Dictionary(grouping: nonEmpty, by: { $0.password })
        return grouped.filter { $0.value.count > 1 }
    }

    public func weakRecords() -> [VaultRecord] {
        records.filter { !$0.password.isEmpty && crypto.passwordStrengthScore($0.password).score <= 2 }
    }

    private func save() throws {
        guard let key = cachedKey, let salt = cachedSalt else {
            throw CryptoError.encryptionFailed
        }
        let plain = try JSONEncoder().encode(records)
        let cipher = try crypto.encryptAESGCM(plaintext: plain, key: key)
        let container = EncryptedVaultContainer(
            version: 1,
            saltBase64: salt.base64EncodedString(),
            ciphertextBase64: cipher.base64EncodedString()
        )
        let encoded = try JSONEncoder().encode(container)
        try encoded.write(to: fileURL, options: [.atomic, .completeFileProtection])
    }
}

public enum KeychainHelper {
    public static func save(key: String, data: Data, service: String = "com.aegis.platform.totp") -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
        var addQuery = query
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(addQuery as CFDictionary, nil) == errSecSuccess
    }

    public static func load(key: String, service: String = "com.aegis.platform.totp") -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess else { return nil }
        return result as? Data
    }
}

public enum BiometricGate {
    public static func authenticate(reason: String) async -> Bool {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            return false
        }
        return await withCheckedContinuation { cont in
            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { success, _ in
                cont.resume(returning: success)
            }
        }
    }
}
