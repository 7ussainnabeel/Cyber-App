import Foundation
import AegisSecurity

public struct IPv4SubnetInfo: Equatable, Sendable {
    public let networkAddress: String
    public let broadcastAddress: String
    public let netmask: String
    public let firstUsable: String
    public let lastUsable: String
    public let usableHosts: UInt32
    public let prefixLength: Int
}

public struct DecodedJWT: Equatable, Sendable {
    public let headerJSON: String
    public let payloadJSON: String
    public let signature: String
    public let isExpired: Bool?
}

public enum ITToolsEngine {
    private static let crypto = CryptoEngine()

    public static func hashes(for input: String) -> [String: String] {
        let data = Data(input.utf8)
        return [
            "MD5": crypto.md5Hex(data),
            "SHA-1": crypto.sha1Hex(data),
            "SHA-256": crypto.sha256Hex(data),
            "SHA-512": crypto.sha512Hex(data)
        ]
    }

    public static func generateUUIDs(count: Int = 5) -> [String] {
        (0..<max(1, min(count, 50))).map { _ in UUID().uuidString }
    }

    public static func base64Encode(_ input: String) -> String {
        Data(input.utf8).base64EncodedString()
    }

    public static func base64Decode(_ input: String) -> String? {
        guard let data = Data(base64Encoded: input.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    public static func urlEncode(_ input: String) -> String {
        input.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? input
    }

    public static func urlDecode(_ input: String) -> String {
        input.removingPercentEncoding ?? input
    }

    public static func formatJSON(_ input: String, pretty: Bool = true) -> Result<String, Error> {
        guard let data = input.data(using: .utf8) else {
            return .failure(CryptoError.invalidInput)
        }
        do {
            let obj = try JSONSerialization.jsonObject(with: data)
            let opts: JSONSerialization.WritingOptions = pretty ? [.prettyPrinted, .sortedKeys] : [.sortedKeys]
            let out = try JSONSerialization.data(withJSONObject: obj, options: opts)
            return .success(String(data: out, encoding: .utf8) ?? "")
        } catch {
            return .failure(error)
        }
    }

    public static func decodeJWT(_ token: String) -> DecodedJWT? {
        let parts = token.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3 else { return nil }

        func b64urlDecode(_ s: Substring) -> Data? {
            var str = String(s).replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
            let rem = str.count % 4
            if rem > 0 { str += String(repeating: "=", count: 4 - rem) }
            return Data(base64Encoded: str)
        }

        guard let hData = b64urlDecode(parts[0]),
              let pData = b64urlDecode(parts[1]) else { return nil }

        let hStr = (try? formatJSON(String(data: hData, encoding: .utf8) ?? "", pretty: true).get()) ?? "{}"
        let pStr = (try? formatJSON(String(data: pData, encoding: .utf8) ?? "", pretty: true).get()) ?? "{}"

        var expired: Bool? = nil
        if let json = try? JSONSerialization.jsonObject(with: pData) as? [String: Any],
           let exp = json["exp"] as? TimeInterval {
            expired = Date(timeIntervalSince1970: exp) < Date()
        }

        return DecodedJWT(headerJSON: hStr, payloadJSON: pStr, signature: String(parts[2]), isExpired: expired)
    }

    public static func calculateIPv4Subnet(_ cidr: String) -> IPv4SubnetInfo? {
        let parts = cidr.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: "/")
        guard parts.count == 2,
              let prefix = Int(parts[1]), (0...32).contains(prefix) else { return nil }
        let octets = parts[0].split(separator: ".").compactMap { UInt32($0) }
        guard octets.count == 4, octets.allSatisfy({ $0 <= 255 }) else { return nil }

        let ip: UInt32 = (octets[0] << 24) | (octets[1] << 16) | (octets[2] << 8) | octets[3]
        let mask: UInt32 = prefix == 0 ? 0 : (~UInt32(0) << (32 - prefix))
        let network = ip & mask
        let broadcast = network | ~mask

        func toIP(_ val: UInt32) -> String {
            "\((val >> 24) & 0xFF).\((val >> 16) & 0xFF).\((val >> 8) & 0xFF).\(val & 0xFF)"
        }

        let total = broadcast &- network &+ 1
        let usable: UInt32 = prefix >= 31 ? total : (total >= 2 ? total - 2 : 0)
        let first = prefix >= 31 ? network : network &+ 1
        let last = prefix >= 31 ? broadcast : broadcast &- 1

        return IPv4SubnetInfo(
            networkAddress: toIP(network),
            broadcastAddress: toIP(broadcast),
            netmask: toIP(mask),
            firstUsable: toIP(first),
            lastUsable: toIP(last),
            usableHosts: usable,
            prefixLength: prefix
        )
    }

    public static func regexMatches(pattern: String, in text: String) -> [String] {
        guard !pattern.isEmpty, let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let ns = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: ns.length))
        return matches.map { ns.substring(with: $0.range) }
    }
}
