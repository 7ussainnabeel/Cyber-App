import Foundation
import AegisCore
import AegisPersistence

public enum BackendConnectionState: String, Sendable {
    case disconnected = "Disconnected (Offline-First)"
    case pairing = "Pairing..."
    case connected = "Connected"
    case error = "Connection Error"
}

public struct BackendProfile: Codable, Equatable, Sendable {
    public var serverURL: String
    public var deviceId: String
    public var deviceName: String
    public var isPaired: Bool
    public var lastSyncedAt: Date?
    public var backendVersion: String?

    public init(
        serverURL: String = "",
        deviceId: String = UUID().uuidString,
        deviceName: String = "iOS Device",
        isPaired: Bool = false,
        lastSyncedAt: Date? = nil,
        backendVersion: String? = nil
    ) {
        self.serverURL = serverURL
        self.deviceId = deviceId
        self.deviceName = deviceName
        self.isPaired = isPaired
        self.lastSyncedAt = lastSyncedAt
        self.backendVersion = backendVersion
    }
}

public struct SyncConflict: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let entityType: String
    public let entityId: UUID
    public let localVersion: Int
    public let remoteVersion: Int
    public let localSummary: String
    public let remoteSummary: String
}

@MainActor
public final class SyncEngine: ObservableObject {
    @Published public private(set) var connectionState: BackendConnectionState = .disconnected
    @Published public var profile: BackendProfile
    @Published public private(set) var pendingCount: Int = 0
    @Published public private(set) var conflicts: [SyncConflict] = []
    @Published public private(set) var lastError: String?

    private let db: LocalDatabase
    private let session: URLSession

    public init(db: LocalDatabase, profile: BackendProfile = BackendProfile()) {
        self.db = db
        self.profile = profile
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 10
        self.session = URLSession(configuration: config)
        refreshPendingCount()
    }

    public func refreshPendingCount() {
        pendingCount = (try? db.pendingSyncEvents().count) ?? 0
    }

    public func checkHealth() async {
        guard let url = URL(string: profile.serverURL),
              url.scheme == "https" || url.scheme == "http",
              !profile.serverURL.isEmpty else {
            connectionState = .disconnected
            return
        }
        let healthURL = url.appendingPathComponent("health")
        do {
            let (data, resp) = try await session.data(from: healthURL)
            if let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) {
                if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let ver = json["version"] as? String {
                    profile.backendVersion = ver
                }
                connectionState = .connected
                lastError = nil
            } else {
                connectionState = .error
                lastError = "Backend returned non-2xx status."
            }
        } catch {
            connectionState = .disconnected
            lastError = error.localizedDescription
        }
    }

    public func syncNow() async {
        refreshPendingCount()
        guard connectionState == .connected, let baseURL = URL(string: profile.serverURL) else {
            return
        }
        let events = (try? db.pendingSyncEvents()) ?? []
        guard !events.isEmpty else {
            profile.lastSyncedAt = Date()
            return
        }

        var req = URLRequest(url: baseURL.appendingPathComponent("api/v1/sync/push"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        req.httpBody = try? encoder.encode(events)

        do {
            let (_, resp) = try await session.data(for: req)
            if let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) {
                try? db.acknowledgeSyncEvents(events.map(\.eventId))
                profile.lastSyncedAt = Date()
                refreshPendingCount()
            }
        } catch {
            lastError = error.localizedDescription
        }
    }

    public func disconnect() {
        connectionState = .disconnected
        profile.isPaired = false
        lastError = nil
    }
}
