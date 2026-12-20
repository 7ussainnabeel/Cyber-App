import Foundation
import CoreBluetooth
import CryptoKit
import AegisCore
import AegisSecurity

public struct BLEPeer: Identifiable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var rssi: Int
    public var lastSeen: Date
    public var isBitChatCompatible: Bool
}

public struct BitChatMessage: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let senderPeerId: String
    public let senderName: String
    public let channel: String
    public let body: String
    public let timestamp: Date
    public let isEncrypted: Bool
    public var hopCount: Int

    public init(
        id: UUID = UUID(),
        senderPeerId: String,
        senderName: String,
        channel: String = "mesh-general",
        body: String,
        timestamp: Date = Date(),
        isEncrypted: Bool = true,
        hopCount: Int = 0
    ) {
        self.id = id
        self.senderPeerId = senderPeerId
        self.senderName = senderName
        self.channel = channel
        self.body = body
        self.timestamp = timestamp
        self.isEncrypted = isEncrypted
        self.hopCount = hopCount
    }
}

@MainActor
public final class BitChatBLEManager: NSObject, ObservableObject {
    public nonisolated static let serviceUUID = CBUUID(string: "F47B5E2D-4A9E-4C5A-9B3F-8E1D2C3A4B5C")
    public nonisolated static let messageCharUUID = CBUUID(string: "A1B2C3D4-E5F6-4A5B-8C9D-0E1F2A3B4C5D")

    @Published public private(set) var bluetoothState: String = "Uninitialized"
    @Published public private(set) var isScanning: Bool = false
    @Published public private(set) var discoveredPeers: [BLEPeer] = []
    @Published public private(set) var messages: [BitChatMessage] = []
    @Published public private(set) var storeAndForwardQueue: [BitChatMessage] = []

    private var centralManager: CBCentralManager?
    private let crypto = CryptoEngine()
    private var meshKey: SymmetricKey

    public override init() {
        let seed = SHA256.hash(data: Data("aegis-bitchat-local-mesh-v1".utf8))
        self.meshKey = SymmetricKey(data: seed)
        super.init()
    }

    public func startScanning() {
        if centralManager == nil {
            centralManager = CBCentralManager(delegate: self, queue: nil)
        }
        isScanning = true
        if centralManager?.state == .poweredOn {
            centralManager?.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
        }
    }

    public func stopScanning() {
        isScanning = false
        centralManager?.stopScan()
    }

    public func sendLocalMeshMessage(text: String, channel: String = "mesh-general", senderName: String = "This iOS Device") {
        let msg = BitChatMessage(
            senderPeerId: "local-ios",
            senderName: senderName,
            channel: channel,
            body: text,
            isEncrypted: true,
            hopCount: 0
        )
        messages.append(msg)
        if discoveredPeers.isEmpty {
            storeAndForwardQueue.append(msg)
        }
    }

    public func encryptWirePayload(_ message: BitChatMessage) throws -> Data {
        let plain = try JSONEncoder().encode(message)
        return try crypto.encryptChaCha(plaintext: plain, key: meshKey)
    }

    public func decryptWirePayload(_ data: Data) throws -> BitChatMessage {
        let plain = try crypto.decryptChaCha(combined: data, key: meshKey)
        return try JSONDecoder().decode(BitChatMessage.self, from: plain)
    }
}

extension BitChatBLEManager: CBCentralManagerDelegate {
    nonisolated public func centralManagerDidUpdateState(_ central: CBCentralManager) {
        Task { @MainActor in
            switch central.state {
            case .poweredOn:
                bluetoothState = "Powered On"
                if isScanning {
                    central.scanForPeripherals(withServices: nil, options: nil)
                }
            case .poweredOff: bluetoothState = "Powered Off"
            case .unauthorized: bluetoothState = "Unauthorized (Grant Bluetooth Permission)"
            case .unsupported: bluetoothState = "Unsupported on this device/simulator"
            case .resetting: bluetoothState = "Resetting"
            default: bluetoothState = "Unknown"
            }
        }
    }

    nonisolated public func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let uuid = peripheral.identifier
        let name = peripheral.name ?? (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? "Unknown BLE Device"
        let services = advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []
        let isBitChat = services.contains(Self.serviceUUID)
        let rssiVal = RSSI.intValue

        Task { @MainActor in
            let peer = BLEPeer(id: uuid, name: name, rssi: rssiVal, lastSeen: Date(), isBitChatCompatible: isBitChat)
            if let idx = discoveredPeers.firstIndex(where: { $0.id == uuid }) {
                discoveredPeers[idx] = peer
            } else {
                discoveredPeers.append(peer)
            }
        }
    }
}
