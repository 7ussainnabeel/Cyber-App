import Foundation
import CryptoKit
import CommonCrypto

public enum CryptoError: Error, LocalizedError {
    case invalidKeyLength
    case encryptionFailed
    case decryptionFailed
    case keyDerivationFailed
    case invalidInput

    public var errorDescription: String? {
        switch self {
        case .invalidKeyLength: return "Invalid symmetric key length."
        case .encryptionFailed: return "Encryption operation failed."
        case .decryptionFailed: return "Decryption failed or authentication tag mismatch."
        case .keyDerivationFailed: return "Key derivation failed."
        case .invalidInput: return "Invalid input data."
        }
    }
}

public struct CryptoEngine {
    public init() {}

    public func deriveKeyPBKDF2(password: String, salt: Data, iterations: Int = 100_000, keyByteCount: Int = 32) throws -> SymmetricKey {
        guard let passwordData = password.data(using: .utf8), !passwordData.isEmpty else {
            throw CryptoError.invalidInput
        }
        var derivedBytes = [UInt8](repeating: 0, count: keyByteCount)
        let status = derivedBytes.withUnsafeMutableBytes { derivedPtr in
            salt.withUnsafeBytes { saltPtr in
                passwordData.withUnsafeBytes { passPtr in
                    CCKeyDerivationPBKDF(
                        CCPBKDFAlgorithm(kCCPBKDF2),
                        passPtr.baseAddress?.assumingMemoryBound(to: Int8.self),
                        passwordData.count,
                        saltPtr.baseAddress?.assumingMemoryBound(to: UInt8.self),
                        salt.count,
                        CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
                        UInt32(iterations),
                        derivedPtr.baseAddress?.assumingMemoryBound(to: UInt8.self),
                        keyByteCount
                    )
                }
            }
        }
        guard status == kCCSuccess else {
            throw CryptoError.keyDerivationFailed
        }
        return SymmetricKey(data: Data(derivedBytes))
    }

    public func encryptAESGCM(plaintext: Data, key: SymmetricKey) throws -> Data {
        let sealed = try AES.GCM.seal(plaintext, using: key)
        guard let combined = sealed.combined else {
            throw CryptoError.encryptionFailed
        }
        return combined
    }

    public func decryptAESGCM(combined: Data, key: SymmetricKey) throws -> Data {
        let box = try AES.GCM.SealedBox(combined: combined)
        return try AES.GCM.open(box, using: key)
    }

    public func encryptChaCha(plaintext: Data, key: SymmetricKey) throws -> Data {
        let sealed = try ChaChaPoly.seal(plaintext, using: key)
        return sealed.combined
    }

    public func decryptChaCha(combined: Data, key: SymmetricKey) throws -> Data {
        let box = try ChaChaPoly.SealedBox(combined: combined)
        return try ChaChaPoly.open(box, using: key)
    }

    public func randomBytes(count: Int) -> Data {
        var bytes = [UInt8](repeating: 0, count: count)
        _ = SecRandomCopyBytes(kSecRandomDefault, count, &bytes)
        return Data(bytes)
    }

    public func sha256Hex(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    public func sha512Hex(_ data: Data) -> String {
        SHA512.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    public func sha1Hex(_ data: Data) -> String {
        Insecure.SHA1.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    public func md5Hex(_ data: Data) -> String {
        Insecure.MD5.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    public func generatePassword(
        length: Int = 20,
        uppercase: Bool = true,
        lowercase: Bool = true,
        numbers: Bool = true,
        symbols: Bool = true
    ) -> String {
        var pool = ""
        if uppercase { pool += "ABCDEFGHIJKLMNOPQRSTUVWXYZ" }
        if lowercase { pool += "abcdefghijklmnopqrstuvwxyz" }
        if numbers { pool += "0123456789" }
        if symbols { pool += "!@#$%^&*()-_=+[]{}|;:,.<>?" }
        if pool.isEmpty { pool = "abcdefghijklmnopqrstuvwxyz0123456789" }

        let chars = Array(pool)
        var result = ""
        result.reserveCapacity(max(8, length))
        for _ in 0..<max(8, length) {
            var idx: UInt32 = 0
            _ = SecRandomCopyBytes(kSecRandomDefault, 4, &idx)
            result.append(chars[Int(idx) % chars.count])
        }
        return result
    }

    public func passwordStrengthScore(_ password: String) -> (score: Int, label: String) {
        if password.isEmpty { return (0, "Empty") }
        var charset = 0
        if password.rangeOfCharacter(from: .lowercaseLetters) != nil { charset += 26 }
        if password.rangeOfCharacter(from: .uppercaseLetters) != nil { charset += 26 }
        if password.rangeOfCharacter(from: .decimalDigits) != nil { charset += 10 }
        if password.rangeOfCharacter(from: CharacterSet.alphanumerics.inverted) != nil { charset += 32 }
        let entropy = Double(password.count) * log2(Double(max(charset, 1)))
        switch entropy {
        case ..<35: return (1, "Weak")
        case 35..<55: return (2, "Fair")
        case 55..<75: return (3, "Good")
        case 75..<95: return (4, "Strong")
        default: return (5, "Very Strong")
        }
    }
}
