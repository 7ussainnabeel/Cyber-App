import Foundation
#if canImport(CoreNFC) && os(iOS)
import CoreNFC
#endif

public struct NFCRecordSummary: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let typeNameFormat: String
    public let type: String
    public let payloadText: String
    public let byteCount: Int

    public init(id: UUID = UUID(), typeNameFormat: String, type: String, payloadText: String, byteCount: Int) {
        self.id = id
        self.typeNameFormat = typeNameFormat
        self.type = type
        self.payloadText = payloadText
        self.byteCount = byteCount
    }
}

@MainActor
public final class NFCLabManager: NSObject, ObservableObject {
    @Published public private(set) var isSupported: Bool = false
    @Published public private(set) var statusMessage: String = "Ready"
    @Published public private(set) var scannedRecords: [NFCRecordSummary] = []

    #if canImport(CoreNFC) && os(iOS)
    private var readerSession: NFCNDEFReaderSession?
    private var pendingWriteText: String?
    #endif

    public override init() {
        super.init()
        #if canImport(CoreNFC) && os(iOS)
        self.isSupported = NFCNDEFReaderSession.readingAvailable
        if !isSupported {
            self.statusMessage = "CoreNFC NDEF reading is unavailable on this device/simulator."
        }
        #else
        self.isSupported = false
        self.statusMessage = "CoreNFC is only available on physical iOS devices."
        #endif
    }

    public func startReadSession() {
        #if canImport(CoreNFC) && os(iOS)
        guard NFCNDEFReaderSession.readingAvailable else {
            statusMessage = "NFC hardware not available on this device."
            return
        }
        pendingWriteText = nil
        readerSession = NFCNDEFReaderSession(delegate: self, queue: nil, invalidateAfterFirstRead: true)
        readerSession?.alertMessage = "Hold your iPhone near an NDEF tag to inspect."
        readerSession?.begin()
        statusMessage = "Scanning for NDEF tag..."
        #else
        statusMessage = "NFC scanning requires a physical iOS device."
        #endif
    }

    public func startWriteTextSession(text: String) {
        #if canImport(CoreNFC) && os(iOS)
        guard NFCNDEFReaderSession.readingAvailable else {
            statusMessage = "NFC hardware not available on this device."
            return
        }
        pendingWriteText = text
        readerSession = NFCNDEFReaderSession(delegate: self, queue: nil, invalidateAfterFirstRead: false)
        readerSession?.alertMessage = "Hold your iPhone near a writable NDEF tag."
        readerSession?.begin()
        statusMessage = "Ready to write NDEF text record..."
        #else
        statusMessage = "NFC writing requires a physical iOS device."
        #endif
    }
}

#if canImport(CoreNFC) && os(iOS)
extension NFCLabManager: NFCNDEFReaderSessionDelegate {
    nonisolated public func readerSession(_ session: NFCNDEFReaderSession, didInvalidateWithError error: Error) {
        Task { @MainActor in
            statusMessage = "NFC session ended: \(error.localizedDescription)"
        }
    }

    nonisolated public func readerSession(_ session: NFCNDEFReaderSession, didDetectNDEFs messages: [NFCNDEFMessage]) {
        let parsed: [NFCRecordSummary] = messages.flatMap { msg in
            msg.records.map { rec in
                let text = String(data: rec.payload, encoding: .utf8) ?? rec.payload.map { String(format: "%02x", $0) }.joined(separator: " ")
                return NFCRecordSummary(
                    typeNameFormat: "\(rec.typeNameFormat.rawValue)",
                    type: String(data: rec.type, encoding: .utf8) ?? "raw",
                    payloadText: text,
                    byteCount: rec.payload.count
                )
            }
        }
        Task { @MainActor in
            scannedRecords = parsed
            statusMessage = "Read \(parsed.count) NDEF record(s)."
        }
    }
}
#endif
