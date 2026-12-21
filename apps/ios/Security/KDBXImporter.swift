import Foundation
import CryptoKit
import CommonCrypto
import zlib

public enum KDBXError: Error, LocalizedError {
    case invalidSignature
    case unsupportedVersion(String)
    case wrongPasswordOrCorrupted
    case decompressionFailed
    case noEntriesFound

    public var errorDescription: String? {
        switch self {
        case .invalidSignature: return "Not a valid KeePass (.kdbx) or KeePass XML file."
        case .unsupportedVersion(let v): return "Unsupported KDBX version: \(v). Use KDBX 3.x or KeePass 2.x XML export."
        case .wrongPasswordOrCorrupted: return "Wrong master password or corrupted KDBX file."
        case .decompressionFailed: return "Failed to decompress KDBX payload."
        case .noEntriesFound: return "No password entries found in KeePass file."
        }
    }
}

public enum KDBXImporter {
    private static let kdbxSig1: UInt32 = 0x9AA2D903
    private static let kdbxSig2: UInt32 = 0xB54BFB67

    public static func importData(_ data: Data, masterPassword: String) throws -> [VaultRecord] {
        // 1. Check for KeePass 2.x XML export directly
        if let text = String(data: data, encoding: .utf8), text.contains("<KeePassFile>") {
            let records = parseKeePassXML(text)
            if records.isEmpty { throw KDBXError.noEntriesFound }
            return records
        }

        // 2. Binary KDBX 3.x parser
        guard data.count >= 12 else { throw KDBXError.invalidSignature }
        let sig1 = data.readUInt32LE(at: 0)
        let sig2 = data.readUInt32LE(at: 4)
        guard sig1 == kdbxSig1 && sig2 == kdbxSig2 else {
            throw KDBXError.invalidSignature
        }
        let minorVer = data.readUInt16LE(at: 8)
        let majorVer = data.readUInt16LE(at: 10)
        guard majorVer == 3 else {
            throw KDBXError.unsupportedVersion("\(majorVer).\(minorVer)")
        }

        var offset = 12
        var compressionFlags: UInt32 = 1
        var masterSeed = Data()
        var transformSeed = Data()
        var transformRounds: UInt64 = 6000
        var encryptionIV = Data()
        var protectedStreamKey = Data()
        var streamStartBytes = Data()
        var innerRandomStreamId: UInt32 = 2

        while offset + 3 <= data.count {
            let fieldId = data[offset]
            let fieldLen = Int(data.readUInt16LE(at: offset + 1))
            offset += 3
            guard offset + fieldLen <= data.count else { throw KDBXError.wrongPasswordOrCorrupted }
            let fieldData = data.subdata(in: offset..<(offset + fieldLen))
            offset += fieldLen

            switch fieldId {
            case 0: // End of header
                break
            case 3:
                if fieldData.count >= 4 { compressionFlags = fieldData.readUInt32LE(at: 0) }
            case 4:
                masterSeed = fieldData
            case 5:
                transformSeed = fieldData
            case 6:
                if fieldData.count >= 8 { transformRounds = fieldData.readUInt64LE(at: 0) }
            case 7:
                encryptionIV = fieldData
            case 8:
                protectedStreamKey = fieldData
            case 9:
                streamStartBytes = fieldData
            case 10:
                if fieldData.count >= 4 { innerRandomStreamId = fieldData.readUInt32LE(at: 0) }
            default:
                break
            }
            if fieldId == 0 { break }
        }

        let encryptedPayload = data.subdata(in: offset..<data.count)
        guard masterSeed.count == 32, transformSeed.count == 32, encryptionIV.count == 16 else {
            throw KDBXError.wrongPasswordOrCorrupted
        }

        // Composite Key = SHA256(SHA256(password))
        let passHash = Data(SHA256.hash(data: Data(masterPassword.utf8)))
        var transformed = Data(SHA256.hash(data: passHash))

        // Transform key with AES-256-ECB for transformRounds
        transformed = try aesECBRounds(data: transformed, key: transformSeed, rounds: transformRounds)
        let finalKey = Data(SHA256.hash(data: masterSeed + transformed))

        // Decrypt AES-256-CBC
        let decrypted = try aesCBCDecrypt(data: encryptedPayload, key: finalKey, iv: encryptionIV)
        guard decrypted.count > 32, decrypted.prefix(32) == streamStartBytes else {
            throw KDBXError.wrongPasswordOrCorrupted
        }

        var inner = decrypted.subdata(in: 32..<decrypted.count)
        // KDBX 3.x uses hashed blocks: 4B index + 32B SHA256 + 4B size + payload
        inner = try unpackHashedBlocks(inner)

        let xmlData: Data
        if compressionFlags == 1 {
            xmlData = try gunzip(inner)
        } else {
            xmlData = inner
        }

        guard let xmlText = String(data: xmlData, encoding: .utf8) else {
            throw KDBXError.wrongPasswordOrCorrupted
        }
        let salsa = (innerRandomStreamId == 2 && !protectedStreamKey.isEmpty)
            ? Salsa20Stream(key: Data(SHA256.hash(data: protectedStreamKey)))
            : nil
        let records = parseKeePassXML(xmlText, salsa: salsa)
        if records.isEmpty { throw KDBXError.noEntriesFound }
        return records
    }

    private static func aesECBRounds(data: Data, key: Data, rounds: UInt64) throws -> Data {
        var block = [UInt8](data)
        let keyBytes = [UInt8](key)
        var cryptor: CCCryptorRef?
        guard CCCryptorCreate(
            CCOperation(kCCEncrypt),
            CCAlgorithm(kCCAlgorithmAES),
            CCOptions(kCCOptionECBMode),
            keyBytes,
            keyBytes.count,
            nil,
            &cryptor
        ) == kCCSuccess, let ref = cryptor else {
            throw KDBXError.wrongPasswordOrCorrupted
        }
        defer { CCCryptorRelease(ref) }

        var outBuf = [UInt8](repeating: 0, count: 32)
        var outLen = 0
        for _ in 0..<rounds {
            let status = CCCryptorUpdate(ref, &block, 32, &outBuf, 32, &outLen)
            if status != kCCSuccess { throw KDBXError.wrongPasswordOrCorrupted }
            block = outBuf
        }
        return Data(SHA256.hash(data: Data(block)))
    }

    private static func aesCBCDecrypt(data: Data, key: Data, iv: Data) throws -> Data {
        var out = [UInt8](repeating: 0, count: data.count + kCCBlockSizeAES128)
        var outLen = 0
        let status = data.withUnsafeBytes { dataPtr in
            key.withUnsafeBytes { keyPtr in
                iv.withUnsafeBytes { ivPtr in
                    CCCrypt(
                        CCOperation(kCCDecrypt),
                        CCAlgorithm(kCCAlgorithmAES),
                        CCOptions(kCCOptionPKCS7Padding),
                        keyPtr.baseAddress, key.count,
                        ivPtr.baseAddress,
                        dataPtr.baseAddress, data.count,
                        &out, out.count,
                        &outLen
                    )
                }
            }
        }
        guard status == kCCSuccess else { throw KDBXError.wrongPasswordOrCorrupted }
        return Data(out.prefix(outLen))
    }

    private static func unpackHashedBlocks(_ data: Data) throws -> Data {
        var result = Data()
        var offset = 0
        while offset + 40 <= data.count {
            let size = Int(data.readUInt32LE(at: offset + 36))
            offset += 40
            if size == 0 { break }
            guard offset + size <= data.count else { throw KDBXError.wrongPasswordOrCorrupted }
            result.append(data.subdata(in: offset..<(offset + size)))
            offset += size
        }
        return result
    }

    private static func gunzip(_ data: Data) throws -> Data {
        guard !data.isEmpty else { return Data() }
        var stream = z_stream()
        var status = inflateInit2_(&stream, 16 + MAX_WBITS, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size))
        guard status == Z_OK else { throw KDBXError.decompressionFailed }
        defer { inflateEnd(&stream) }

        var output = Data()
        let chunkSize = 16384
        var buffer = [UInt8](repeating: 0, count: chunkSize)

        data.withUnsafeBytes { rawPtr in
            guard let base = rawPtr.bindMemory(to: Bytef.self).baseAddress else { return }
            stream.next_in = UnsafeMutablePointer(mutating: base)
            stream.avail_in = uInt(data.count)
            repeat {
                let bufCount = buffer.count
                buffer.withUnsafeMutableBytes { outPtr in
                    stream.next_out = outPtr.bindMemory(to: Bytef.self).baseAddress
                    stream.avail_out = uInt(bufCount)
                    status = inflate(&stream, Z_NO_FLUSH)
                }
                let written = chunkSize - Int(stream.avail_out)
                if written > 0 { output.append(buffer, count: written) }
            } while status == Z_OK
        }
        guard status == Z_STREAM_END else { throw KDBXError.decompressionFailed }
        return output
    }

    public static func parseKeePassXML(_ xml: String, salsa: Salsa20Stream? = nil) -> [VaultRecord] {
        var records: [VaultRecord] = []
        let entryBlocks = xml.components(separatedBy: "<Entry>")
        for block in entryBlocks.dropFirst() {
            guard let endRange = block.range(of: "</Entry>") else { continue }
            let entryXML = String(block[..<endRange.lowerBound])
            let fields = extractEntryFields(entryXML, salsa: salsa)
            let title = fields["Title"] ?? ""
            let user = fields["UserName"] ?? ""
            let pass = fields["Password"] ?? ""
            let url = fields["URL"] ?? ""
            let notes = fields["Notes"] ?? ""
            if !title.isEmpty || !user.isEmpty || !pass.isEmpty {
                records.append(VaultRecord(
                    title: title.isEmpty ? "KeePass Entry" : title,
                    username: user,
                    password: pass,
                    url: url,
                    notes: notes,
                    folder: "KeePass Import"
                ))
            }
        }
        return records
    }

    public static func exportKeePassXML(_ records: [VaultRecord]) -> String {
        func esc(_ s: String) -> String {
            s.replacingOccurrences(of: "&", with: "&amp;")
                .replacingOccurrences(of: "<", with: "&lt;")
                .replacingOccurrences(of: ">", with: "&gt;")
                .replacingOccurrences(of: "\"", with: "&quot;")
        }
        let entries = records.map { r in
            """
                <Entry>
                  <String><Key>Title</Key><Value>\(esc(r.title))</Value></String>
                  <String><Key>UserName</Key><Value>\(esc(r.username))</Value></String>
                  <String><Key>Password</Key><Value>\(esc(r.password))</Value></String>
                  <String><Key>URL</Key><Value>\(esc(r.url))</Value></String>
                  <String><Key>Notes</Key><Value>\(esc(r.notes))</Value></String>
                </Entry>
            """
        }.joined(separator: "\n")
        return """
        <?xml version="1.0" encoding="utf-8" standalone="yes"?>
        <KeePassFile>
          <Root>
            <Group>
              <Name>Aegis Vault</Name>
        \(entries)
            </Group>
          </Root>
        </KeePassFile>
        """
    }

    private static func extractEntryFields(_ entryXML: String, salsa: Salsa20Stream? = nil) -> [String: String] {
        var map: [String: String] = [:]
        let parts = entryXML.components(separatedBy: "<String>")
        for p in parts.dropFirst() {
            guard let kStart = p.range(of: "<Key>"),
                  let kEnd = p.range(of: "</Key>"),
                  kStart.upperBound <= kEnd.lowerBound else { continue }
            let key = String(p[kStart.upperBound..<kEnd.lowerBound])

            if let vStart = p.range(of: "<Value"),
               let tagClose = p[vStart.upperBound...].firstIndex(of: ">"),
               let vEnd = p.range(of: "</Value>"),
               p.index(after: tagClose) <= vEnd.lowerBound {
                let attrs = String(p[vStart.upperBound..<tagClose])
                var val = String(p[p.index(after: tagClose)..<vEnd.lowerBound])
                    .replacingOccurrences(of: "&amp;", with: "&")
                    .replacingOccurrences(of: "&lt;", with: "<")
                    .replacingOccurrences(of: "&gt;", with: ">")
                    .replacingOccurrences(of: "&quot;", with: "\"")
                if attrs.contains("Protected=\"True\"") || attrs.contains("ProtectInMemory=\"True\""),
                   let salsa, let cipher = Data(base64Encoded: val) {
                    let plain = salsa.xor(cipher)
                    val = String(data: plain, encoding: .utf8) ?? val
                }
                map[key] = val
            }
        }
        return map
    }
}

public final class Salsa20Stream {
    private var state: [UInt32]
    private var keyStream: [UInt8] = []
    private var pos = 64

    public init(key: Data) {
        let k = [UInt8](key.prefix(32))
        let iv: [UInt8] = [0xE8, 0x30, 0x09, 0x4B, 0x97, 0x20, 0x5D, 0x2A]
        func u32(_ b: [UInt8], _ i: Int) -> UInt32 {
            UInt32(b[i]) | (UInt32(b[i+1]) << 8) | (UInt32(b[i+2]) << 16) | (UInt32(b[i+3]) << 24)
        }
        self.state = [
            0x61707865, u32(k, 0), u32(k, 4), u32(k, 8),
            u32(k, 12), 0x3320646E, u32(iv, 0), u32(iv, 4),
            0, 0, 0x79622D32, u32(k, 16),
            u32(k, 20), u32(k, 24), u32(k, 28), 0x6B206574
        ]
    }

    public func xor(_ data: Data) -> Data {
        var out = [UInt8](repeating: 0, count: data.count)
        for (idx, b) in data.enumerated() {
            if pos >= 64 {
                refill()
                pos = 0
            }
            out[idx] = b ^ keyStream[pos]
            pos += 1
        }
        return Data(out)
    }

    private func refill() {
        var x = state
        func rotl(_ v: UInt32, _ n: UInt32) -> UInt32 { (v << n) | (v >> (32 - n)) }
        for _ in 0..<10 {
            x[4] ^= rotl(x[0] &+ x[12], 7); x[8] ^= rotl(x[4] &+ x[0], 9)
            x[12] ^= rotl(x[8] &+ x[4], 13); x[0] ^= rotl(x[12] &+ x[8], 18)
            x[9] ^= rotl(x[5] &+ x[1], 7); x[13] ^= rotl(x[9] &+ x[5], 9)
            x[1] ^= rotl(x[13] &+ x[9], 13); x[5] ^= rotl(x[1] &+ x[13], 18)
            x[14] ^= rotl(x[10] &+ x[6], 7); x[2] ^= rotl(x[14] &+ x[10], 9)
            x[6] ^= rotl(x[2] &+ x[14], 13); x[10] ^= rotl(x[6] &+ x[2], 18)
            x[3] ^= rotl(x[15] &+ x[11], 7); x[7] ^= rotl(x[3] &+ x[15], 9)
            x[11] ^= rotl(x[7] &+ x[3], 13); x[15] ^= rotl(x[11] &+ x[7], 18)

            x[1] ^= rotl(x[0] &+ x[3], 7); x[2] ^= rotl(x[1] &+ x[0], 9)
            x[3] ^= rotl(x[2] &+ x[1], 13); x[0] ^= rotl(x[3] &+ x[2], 18)
            x[6] ^= rotl(x[5] &+ x[4], 7); x[7] ^= rotl(x[6] &+ x[5], 9)
            x[4] ^= rotl(x[7] &+ x[6], 13); x[5] ^= rotl(x[4] &+ x[7], 18)
            x[11] ^= rotl(x[10] &+ x[9], 7); x[8] ^= rotl(x[11] &+ x[10], 9)
            x[9] ^= rotl(x[8] &+ x[11], 13); x[10] ^= rotl(x[9] &+ x[8], 18)
            x[12] ^= rotl(x[15] &+ x[14], 7); x[13] ^= rotl(x[12] &+ x[15], 9)
            x[14] ^= rotl(x[13] &+ x[12], 13); x[15] ^= rotl(x[14] &+ x[13], 18)
        }
        var stream = [UInt8](repeating: 0, count: 64)
        for i in 0..<16 {
            let w = x[i] &+ state[i]
            stream[i*4] = UInt8(w & 0xFF)
            stream[i*4+1] = UInt8((w >> 8) & 0xFF)
            stream[i*4+2] = UInt8((w >> 16) & 0xFF)
            stream[i*4+3] = UInt8((w >> 24) & 0xFF)
        }
        keyStream = stream
        state[8] = state[8] &+ 1
        if state[8] == 0 { state[9] = state[9] &+ 1 }
    }
}

private extension Data {
    func readUInt16LE(at offset: Int) -> UInt16 {
        UInt16(self[offset]) | (UInt16(self[offset + 1]) << 8)
    }

    func readUInt32LE(at offset: Int) -> UInt32 {
        UInt32(self[offset]) |
        (UInt32(self[offset + 1]) << 8) |
        (UInt32(self[offset + 2]) << 16) |
        (UInt32(self[offset + 3]) << 24)
    }

    func readUInt64LE(at offset: Int) -> UInt64 {
        UInt64(readUInt32LE(at: offset)) | (UInt64(readUInt32LE(at: offset + 4)) << 32)
    }
}
