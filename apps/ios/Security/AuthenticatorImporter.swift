import Foundation
import CryptoKit

public enum AuthenticatorImportError: Error, LocalizedError {
    case invalidFormat
    case encrypted2FASNotSupported
    case emptyImport

    public var errorDescription: String? {
        switch self {
        case .invalidFormat: return "Unrecognized 2FA backup or migration format."
        case .encrypted2FASNotSupported: return "Encrypted .2fas backups are not supported; export an unencrypted 2FAS backup."
        case .emptyImport: return "No valid 2FA accounts were found."
        }
    }
}

public enum AuthenticatorImporter {
    public static func encodeBase32(_ data: Data) -> String {
        let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567")
        var result = ""
        var buffer: UInt32 = 0
        var bitsLeft = 0
        for byte in data {
            buffer = (buffer << 8) | UInt32(byte)
            bitsLeft += 8
            while bitsLeft >= 5 {
                let idx = Int((buffer >> (bitsLeft - 5)) & 0x1F)
                result.append(alphabet[idx])
                bitsLeft -= 5
            }
        }
        if bitsLeft > 0 {
            let idx = Int((buffer << (5 - bitsLeft)) & 0x1F)
            result.append(alphabet[idx])
        }
        return result
    }

    /// Imports Google Authenticator `otpauth-migration://offline?data=...` URI (Protobuf MigrationPayload)
    public static func parseGoogleMigrationURI(_ uriString: String) -> [OTPAccount] {
        guard let url = URL(string: uriString.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme?.lowercased() == "otpauth-migration",
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let dataParam = components.queryItems?.first(where: { $0.name == "data" })?.value else {
            return []
        }
        var b64 = dataParam
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let rem = b64.count % 4
        if rem > 0 { b64 += String(repeating: "=", count: 4 - rem) }
        guard let payload = Data(base64Encoded: b64) else { return [] }
        return decodeMigrationPayload(payload)
    }

    private static func decodeMigrationPayload(_ data: Data) -> [OTPAccount] {
        var accounts: [OTPAccount] = []
        var i = 0
        let bytes = [UInt8](data)
        while i < bytes.count {
            let (tag, nextIdx) = readVarint(bytes, start: i)
            i = nextIdx
            let fieldNumber = Int(tag >> 3)
            let wireType = Int(tag & 0x07)
            if wireType == 2 {
                let (len, dataStart) = readVarint(bytes, start: i)
                let end = min(bytes.count, dataStart + Int(len))
                let slice = Array(bytes[dataStart..<end])
                i = end
                if fieldNumber == 1, let acc = decodeOtpParameters(slice) {
                    accounts.append(acc)
                }
            } else if wireType == 0 {
                let (_, next) = readVarint(bytes, start: i)
                i = next
            } else {
                break
            }
        }
        return accounts
    }

    private static func decodeOtpParameters(_ bytes: [UInt8]) -> OTPAccount? {
        var secret = Data()
        var name = ""
        var issuer = ""
        var algorithm: OTPAlgorithm = .sha1
        var digits = 6
        var type: OTPType = .totp
        var counter: UInt64 = 0

        var i = 0
        while i < bytes.count {
            let (tag, nextIdx) = readVarint(bytes, start: i)
            i = nextIdx
            let fieldNumber = Int(tag >> 3)
            let wireType = Int(tag & 0x07)
            if wireType == 2 {
                let (len, start) = readVarint(bytes, start: i)
                let end = min(bytes.count, start + Int(len))
                let slice = Data(bytes[start..<end])
                i = end
                switch fieldNumber {
                case 1: secret = slice
                case 2: name = String(data: slice, encoding: .utf8) ?? ""
                case 3: issuer = String(data: slice, encoding: .utf8) ?? ""
                default: break
                }
            } else if wireType == 0 {
                let (val, next) = readVarint(bytes, start: i)
                i = next
                switch fieldNumber {
                case 4:
                    switch val {
                    case 2: algorithm = .sha256
                    case 3: algorithm = .sha512
                    default: algorithm = .sha1
                    }
                case 5:
                    digits = (val == 2) ? 8 : 6
                case 6:
                    type = (val == 1) ? .hotp : .totp
                case 7:
                    counter = val
                default: break
                }
            } else {
                break
            }
        }

        guard !secret.isEmpty else { return nil }
        let base32 = encodeBase32(secret)
        if issuer.isEmpty, name.contains(":") {
            let parts = name.split(separator: ":", maxSplits: 1)
            issuer = String(parts[0])
            name = String(parts[1])
        }
        return OTPAccount(
            issuer: issuer.isEmpty ? "Google Auth" : issuer,
            accountName: name.isEmpty ? "Account" : name,
            type: type,
            algorithm: algorithm,
            digits: digits,
            period: 30,
            counter: counter,
            secretBase32: base32
        )
    }

    private static func readVarint(_ bytes: [UInt8], start: Int) -> (UInt64, Int) {
        var result: UInt64 = 0
        var shift: UInt64 = 0
        var i = start
        while i < bytes.count {
            let b = UInt64(bytes[i])
            i += 1
            result |= (b & 0x7F) << shift
            if (b & 0x80) == 0 { break }
            shift += 7
        }
        return (result, i)
    }

    public static func isEncrypted2FAS(_ data: Data) -> Bool {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let encrypted = json["servicesEncrypted"] as? String, !encrypted.isEmpty,
              (json["services"] as? [[String: Any]])?.isEmpty ?? true else {
            return false
        }
        return true
    }

    /// Decrypts a password-protected `.2fas` backup (`ciphertextAndTag:salt:iv` in `servicesEncrypted`, PBKDF2-SHA256 10,000 rounds + AES-256-GCM)
    public static func importEncrypted2FAS(_ data: Data, password: String) throws -> [OTPAccount] {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let encrypted = json["servicesEncrypted"] as? String, !encrypted.isEmpty else {
            throw AuthenticatorImportError.invalidFormat
        }
        let parts = encrypted.split(separator: ":").map(String.init)
        guard parts.count == 3,
              let cipherAndTag = Data(base64Encoded: parts[0]),
              let salt = Data(base64Encoded: parts[1]),
              let iv = Data(base64Encoded: parts[2]),
              cipherAndTag.count > 16 else {
            throw AuthenticatorImportError.invalidFormat
        }

        let key = try CryptoEngine().deriveKeyPBKDF2(password: password, salt: salt, iterations: 10_000, keyByteCount: 32)
        let ciphertext = cipherAndTag.prefix(cipherAndTag.count - 16)
        let tag = cipherAndTag.suffix(16)
        let nonce = try AES.GCM.Nonce(data: iv)
        let box = try AES.GCM.SealedBox(nonce: nonce, ciphertext: ciphertext, tag: tag)
        let plainData = try AES.GCM.open(box, using: key)

        guard let services = try JSONSerialization.jsonObject(with: plainData) as? [[String: Any]] else {
            throw AuthenticatorImportError.invalidFormat
        }
        let parsed = services.compactMap { parse2FASService($0) }
        guard !parsed.isEmpty else { throw AuthenticatorImportError.emptyImport }
        return parsed
    }

    /// Imports 2FAS (.2fas JSON), Microsoft Authenticator / generic JSON, otpauth:// URI lists, or CSV
    public static func importFromFileData(_ data: Data) throws -> [OTPAccount] {
        // 1. Try JSON (2FAS or Microsoft/Generic JSON)
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let encrypted = json["servicesEncrypted"] as? String, !encrypted.isEmpty,
               (json["services"] as? [[String: Any]])?.isEmpty ?? true {
                throw AuthenticatorImportError.encrypted2FASNotSupported
            }
            if let services = json["services"] as? [[String: Any]] {
                let parsed = services.compactMap { parse2FASService($0) }
                if !parsed.isEmpty { return parsed }
            }
            if let accounts = json["accounts"] as? [[String: Any]] {
                let parsed = accounts.compactMap { parseGenericJsonAccount($0) }
                if !parsed.isEmpty { return parsed }
            }
        }

        // 2. Try plain text lines (otpauth://, otpauth-migration://, or CSV)
        guard let text = String(data: data, encoding: .utf8) else {
            throw AuthenticatorImportError.invalidFormat
        }
        var results: [OTPAccount] = []
        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty { continue }
            if line.hasPrefix("otpauth-migration://") {
                results.append(contentsOf: parseGoogleMigrationURI(line))
            } else if line.hasPrefix("otpauth://"), let acc = TOTPGenerator.parseOTPAuthURI(line) {
                results.append(acc)
            } else {
                // CSV: issuer,account,secret
                let cols = line.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
                if cols.count >= 3, TOTPGenerator.decodeBase32(cols[2]) != nil {
                    results.append(OTPAccount(issuer: cols[0], accountName: cols[1], secretBase32: cols[2]))
                }
            }
        }
        guard !results.isEmpty else { throw AuthenticatorImportError.emptyImport }
        return results
    }

    private static func parse2FASService(_ obj: [String: Any]) -> OTPAccount? {
        guard let secret = obj["secret"] as? String, TOTPGenerator.decodeBase32(secret) != nil else { return nil }
        let otp = obj["otp"] as? [String: Any] ?? [:]
        let issuer = (otp["issuer"] as? String) ?? (obj["name"] as? String) ?? "2FAS"
        let account = (otp["account"] as? String) ?? (otp["label"] as? String) ?? "Account"
        let digits = (otp["digits"] as? Int) ?? 6
        let period = (otp["period"] as? Int) ?? 30
        let algoStr = ((otp["algorithm"] as? String) ?? "SHA1").uppercased()
        let algo = OTPAlgorithm(rawValue: algoStr) ?? .sha1
        let typeStr = ((otp["tokenType"] as? String) ?? "TOTP").lowercased()
        let type: OTPType = (typeStr == "hotp") ? .hotp : .totp
        let counter = UInt64((otp["counter"] as? Int) ?? 0)
        return OTPAccount(issuer: issuer, accountName: account, type: type, algorithm: algo, digits: digits, period: period, counter: counter, secretBase32: secret)
    }

    private static func parseGenericJsonAccount(_ obj: [String: Any]) -> OTPAccount? {
        guard let secret = (obj["secret"] as? String) ?? (obj["secretKey"] as? String),
              TOTPGenerator.decodeBase32(secret) != nil else { return nil }
        let issuer = (obj["issuer"] as? String) ?? (obj["name"] as? String) ?? "Microsoft Auth"
        let account = (obj["accountName"] as? String) ?? (obj["username"] as? String) ?? "Account"
        return OTPAccount(issuer: issuer, accountName: account, secretBase32: secret)
    }
}
