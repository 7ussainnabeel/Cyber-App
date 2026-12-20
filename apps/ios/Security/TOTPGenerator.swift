import Foundation
import CryptoKit

public enum OTPAlgorithm: String, Codable, CaseIterable, Sendable {
    case sha1 = "SHA1"
    case sha256 = "SHA256"
    case sha512 = "SHA512"
}

public enum OTPType: String, Codable, CaseIterable, Sendable {
    case totp
    case hotp
}

public struct OTPAccount: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var issuer: String
    public var accountName: String
    public var type: OTPType
    public var algorithm: OTPAlgorithm
    public var digits: Int
    public var period: Int
    public var counter: UInt64
    public var secretBase32: String

    public init(
        id: UUID = UUID(),
        issuer: String,
        accountName: String,
        type: OTPType = .totp,
        algorithm: OTPAlgorithm = .sha1,
        digits: Int = 6,
        period: Int = 30,
        counter: UInt64 = 0,
        secretBase32: String
    ) {
        self.id = id
        self.issuer = issuer
        self.accountName = accountName
        self.type = type
        self.algorithm = algorithm
        self.digits = digits
        self.period = period
        self.counter = counter
        self.secretBase32 = secretBase32.uppercased().replacingOccurrences(of: " ", with: "")
    }
}

public enum TOTPGenerator {
    public static func decodeBase32(_ input: String) -> Data? {
        let alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"
        let cleaned = input.uppercased()
            .replacingOccurrences(of: "=", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "-", with: "")
        guard !cleaned.isEmpty else { return nil }

        var buffer: UInt32 = 0
        var bitsLeft = 0
        var bytes = [UInt8]()

        for ch in cleaned {
            guard let idx = alphabet.firstIndex(of: ch) else { return nil }
            let val = UInt32(alphabet.distance(from: alphabet.startIndex, to: idx))
            buffer = (buffer << 5) | val
            bitsLeft += 5
            if bitsLeft >= 8 {
                bytes.append(UInt8((buffer >> (bitsLeft - 8)) & 0xFF))
                bitsLeft -= 8
            }
        }
        return Data(bytes)
    }

    public static func generateCode(for account: OTPAccount, date: Date = Date()) -> String {
        guard let keyData = decodeBase32(account.secretBase32), !keyData.isEmpty else {
            return "------"
        }
        let counterValue: UInt64
        switch account.type {
        case .totp:
            let step = max(1, account.period)
            counterValue = UInt64(floor(date.timeIntervalSince1970 / Double(step)))
        case .hotp:
            counterValue = account.counter
        }

        var bigEndianCounter = counterValue.bigEndian
        let counterData = Data(bytes: &bigEndianCounter, count: MemoryLayout<UInt64>.size)
        let key = SymmetricKey(data: keyData)

        let hmacBytes: [UInt8]
        switch account.algorithm {
        case .sha1:
            hmacBytes = Array(HMAC<Insecure.SHA1>.authenticationCode(for: counterData, using: key))
        case .sha256:
            hmacBytes = Array(HMAC<SHA256>.authenticationCode(for: counterData, using: key))
        case .sha512:
            hmacBytes = Array(HMAC<SHA512>.authenticationCode(for: counterData, using: key))
        }

        let offset = Int(hmacBytes.last! & 0x0F)
        let truncated =
            (UInt32(hmacBytes[offset] & 0x7F) << 24) |
            (UInt32(hmacBytes[offset + 1]) << 16) |
            (UInt32(hmacBytes[offset + 2]) << 8) |
            UInt32(hmacBytes[offset + 3])

        let digits = min(max(account.digits, 6), 8)
        let modulo = UInt32(pow(10.0, Double(digits)))
        let otp = truncated % modulo
        return String(format: "%0*u", digits, otp)
    }

    public static func secondsRemaining(period: Int = 30, date: Date = Date()) -> Int {
        let p = max(1, period)
        let elapsed = Int(date.timeIntervalSince1970) % p
        return p - elapsed
    }

    public static func parseOTPAuthURI(_ uriString: String) -> OTPAccount? {
        guard let url = URL(string: uriString),
              url.scheme?.lowercased() == "otpauth",
              let host = url.host?.lowercased(),
              let type = OTPType(rawValue: host) else {
            return nil
        }

        let rawLabel = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let parts = rawLabel.split(separator: ":", maxSplits: 1).map(String.init)
        var issuer = parts.count == 2 ? parts[0] : ""
        let accountName = parts.count == 2 ? parts[1] : rawLabel

        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let query = Dictionary(uniqueKeysWithValues: (components?.queryItems ?? []).compactMap { item in
            item.value.map { (item.name.lowercased(), $0) }
        })

        guard let secret = query["secret"], decodeBase32(secret) != nil else { return nil }
        if let qIssuer = query["issuer"], !qIssuer.isEmpty { issuer = qIssuer }
        let algo = OTPAlgorithm(rawValue: (query["algorithm"] ?? "SHA1").uppercased()) ?? .sha1
        let digits = Int(query["digits"] ?? "6") ?? 6
        let period = Int(query["period"] ?? "30") ?? 30
        let counter = UInt64(query["counter"] ?? "0") ?? 0

        return OTPAccount(
            issuer: issuer.isEmpty ? "Unknown" : issuer,
            accountName: accountName.isEmpty ? "Account" : accountName,
            type: type,
            algorithm: algo,
            digits: digits,
            period: period,
            counter: counter,
            secretBase32: secret
        )
    }
}
