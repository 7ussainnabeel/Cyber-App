import Foundation
import AegisCore
import AegisPersistence

public enum BackendConnectionState: String, Sendable {
    case disconnected = "Disconnected (Offline-First)"
    case pairing = "Pairing..."
    case connected = "Connected"
    case error = "Connection Error"
}

public struct DockerServerEntry: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var serverURL: String
    public var pairingToken: String
    public var enabledProfiles: [String]
    public var isPaired: Bool
    public var backendVersion: String?
    public var lastCheckedAt: Date?

    public init(
        id: UUID = UUID(),
        name: String,
        serverURL: String,
        pairingToken: String = "",
        enabledProfiles: [String] = ["core"],
        isPaired: Bool = false,
        backendVersion: String? = nil,
        lastCheckedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.serverURL = serverURL
        self.pairingToken = pairingToken
        self.enabledProfiles = enabledProfiles
        self.isPaired = isPaired
        self.backendVersion = backendVersion
        self.lastCheckedAt = lastCheckedAt
    }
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
    @Published public var servers: [DockerServerEntry] = []
    @Published public var selectedServerId: UUID?
    @Published public private(set) var pendingCount: Int = 0
    @Published public private(set) var conflicts: [SyncConflict] = []
    @Published public private(set) var lastError: String?
    @Published public private(set) var isBusy: Bool = false
    public var onSyncCompleted: (() -> Void)?

    private let db: LocalDatabase
    private let session: URLSession
    private let storageKey = "com.aegis.platform.dockerServers"
    private let deviceIdKey = "com.aegis.platform.deviceId"

    public init(db: LocalDatabase, profile: BackendProfile = BackendProfile()) {
        self.db = db
        var resolvedProfile = profile
        if let savedId = UserDefaults.standard.string(forKey: deviceIdKey), !savedId.isEmpty {
            resolvedProfile.deviceId = savedId
        } else {
            UserDefaults.standard.set(resolvedProfile.deviceId, forKey: deviceIdKey)
        }
        self.profile = resolvedProfile
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 10
        self.session = URLSession(configuration: config)
        loadSavedServers()
        refreshPendingCount()
    }

    public func refreshPendingCount() {
        pendingCount = (try? db.pendingSyncEvents().count) ?? 0
    }

    public func addServer(name: String, urlString: String, pairingToken: String = "", profiles: [String] = ["core"]) {
        let normalized = Self.normalizeServerURL(urlString)
        guard !normalized.isEmpty else { return }
        let entry = DockerServerEntry(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Docker Server" : name,
            serverURL: normalized,
            pairingToken: pairingToken,
            enabledProfiles: profiles
        )
        servers.append(entry)
        selectServer(entry.id)
        saveServers()
    }

    public func updateServer(id: UUID, name: String, urlString: String, pairingToken: String) {
        let normalized = Self.normalizeServerURL(urlString)
        guard !normalized.isEmpty,
              let idx = servers.firstIndex(where: { $0.id == id }) else { return }
        let urlChanged = servers[idx].serverURL != normalized
        servers[idx].name = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Docker Server" : name
        servers[idx].serverURL = normalized
        servers[idx].pairingToken = pairingToken
        if urlChanged {
            servers[idx].isPaired = false
        }
        if selectedServerId == id {
            selectServer(id)
        }
        saveServers()
    }

    public func removeServer(id: UUID) {
        servers.removeAll { $0.id == id }
        if selectedServerId == id {
            selectedServerId = servers.first?.id
            profile.serverURL = servers.first?.serverURL ?? ""
            if servers.isEmpty {
                connectionState = .disconnected
            }
        }
        saveServers()
    }

    public func selectServer(_ id: UUID) {
        guard let srv = servers.first(where: { $0.id == id }) else { return }
        selectedServerId = id
        profile.serverURL = srv.serverURL
        profile.isPaired = srv.isPaired
        profile.backendVersion = srv.backendVersion
        lastError = nil
    }

    public static func normalizeServerURL(_ raw: String) -> String {
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while trimmed.hasSuffix("/") { trimmed.removeLast() }
        if !trimmed.isEmpty && !trimmed.hasPrefix("http://") && !trimmed.hasPrefix("https://") {
            trimmed = "http://\(trimmed)"
        }
        return trimmed
    }

    public func checkHealth() async {
        guard let url = URL(string: profile.serverURL),
              url.scheme == "https" || url.scheme == "http",
              !profile.serverURL.isEmpty else {
            connectionState = .disconnected
            return
        }
        isBusy = true
        defer { isBusy = false }
        let healthURL = url.appendingPathComponent("health")
        var req = URLRequest(url: healthURL)
        req.setValue(profile.deviceId, forHTTPHeaderField: "X-Device-Id")
        req.setValue(profile.deviceName, forHTTPHeaderField: "X-Device-Name")
        req.setValue("ios", forHTTPHeaderField: "X-Device-Platform")
        do {
            let (data, resp) = try await session.data(for: req)
            if let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) {
                if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    if let ver = json["version"] as? String {
                        profile.backendVersion = ver
                    }
                    if let idx = servers.firstIndex(where: { $0.id == selectedServerId }) {
                        servers[idx].backendVersion = profile.backendVersion
                        servers[idx].lastCheckedAt = Date()
                        if let profs = json["profiles"] as? [String] {
                            servers[idx].enabledProfiles = profs
                        }
                        saveServers()
                    }
                }
                connectionState = .connected
                lastError = nil
                if let idx = servers.firstIndex(where: { $0.id == selectedServerId }),
                   !servers[idx].isPaired,
                   !servers[idx].pairingToken.isEmpty {
                    await pairSelectedServer()
                }
            } else {
                connectionState = .error
                lastError = "Backend returned non-2xx status."
            }
        } catch {
            connectionState = .disconnected
            lastError = error.localizedDescription
        }
    }

    public func pairSelectedServer() async {
        guard let idx = servers.firstIndex(where: { $0.id == selectedServerId }),
              let baseURL = URL(string: servers[idx].serverURL) else {
            lastError = "Select or add a server first."
            return
        }
        isBusy = true
        defer { isBusy = false }
        connectionState = .pairing
        var req = URLRequest(url: baseURL.appendingPathComponent("api/v1/devices/pair"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: String] = [
            "deviceId": profile.deviceId,
            "deviceName": profile.deviceName,
            "platform": "ios",
            "pairingToken": servers[idx].pairingToken
        ]
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        do {
            let (data, resp) = try await session.data(for: req)
            if let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) {
                servers[idx].isPaired = true
                profile.isPaired = true
                connectionState = .connected
                lastError = nil
                saveServers()
            } else {
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                let detail = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["detail"] as? String
                connectionState = .error
                lastError = detail ?? "Pairing rejected by server (HTTP \(code))."
            }
        } catch {
            connectionState = .error
            lastError = error.localizedDescription
        }
    }

    public func syncNow() async {
        refreshPendingCount()
        guard connectionState == .connected, let baseURL = URL(string: profile.serverURL) else {
            return
        }
        isBusy = true
        defer { isBusy = false }

        let events = (try? db.pendingSyncEvents()) ?? []
        if !events.isEmpty {
            var req = URLRequest(url: baseURL.appendingPathComponent("api/v1/sync/push"))
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.setValue(profile.deviceId, forHTTPHeaderField: "X-Device-Id")
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            req.httpBody = try? encoder.encode(events)

            do {
                let (_, resp) = try await session.data(for: req)
                if let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) {
                    try? db.acknowledgeSyncEvents(events.map(\.eventId))
                    refreshPendingCount()
                } else {
                    let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                    lastError = "Sync push rejected (HTTP \(code))."
                    return
                }
            } catch {
                lastError = error.localizedDescription
                return
            }
        }

        // Pull remote entities (including Rackline layouts created on the web)
        do {
            let pullURL = baseURL.appendingPathComponent("api/v1/sync/pull")
            let (data, resp) = try await session.data(from: pullURL)
            if let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode),
               let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let items = obj["items"] as? [[String: Any]] {
                let decoder = JSONDecoder()
                decoder.dateDecodingStrategy = .iso8601
                for item in items {
                    guard let eType = item["entityType"] as? String,
                          let payloadStr = item["payloadJson"] as? String,
                          let payloadData = payloadStr.data(using: .utf8) else { continue }
                    let isTomb = (item["isTombstone"] as? Bool) ?? false
                    if isTomb, let eidStr = item["entityId"] as? String, let uuid = UUID(uuidString: eidStr) {
                        try? db.tombstoneDelete(id: uuid, entityType: eType)
                        continue
                    }
                    switch eType {
                    case "SecurityFinding":
                        if let m = try? decoder.decode(SecurityFinding.self, from: payloadData) {
                            try? db.upsert(m, entityType: eType, title: m.title, searchText: "\(m.title) \(m.affectedAsset) \(m.cveId ?? "")", enqueueSync: false)
                        }
                    case "ProjectTask":
                        if let m = try? decoder.decode(ProjectTask.self, from: payloadData) {
                            try? db.upsert(m, entityType: eType, title: m.title, searchText: "\(m.projectName) \(m.title) \(m.details)", enqueueSync: false)
                        }
                    case "InfrastructureAsset":
                        if let m = try? decoder.decode(InfrastructureAsset.self, from: payloadData) {
                            try? db.upsert(m, entityType: eType, title: m.name, searchText: "\(m.assetTag) \(m.name) \(m.category) \(m.rackName ?? "") \(m.ipAddress ?? "")", enqueueSync: false)
                        }
                    case "KnowledgeDocument":
                        if let m = try? decoder.decode(KnowledgeDocument.self, from: payloadData) {
                            try? db.upsert(m, entityType: eType, title: m.title, searchText: "\(m.title) \(m.category) \(m.markdownBody)", enqueueSync: false)
                        }
                    case "HelpdeskTicket":
                        if let m = try? decoder.decode(HelpdeskTicket.self, from: payloadData) {
                            try? db.upsert(m, entityType: eType, title: m.subject, searchText: "\(m.ticketNumber) \(m.subject) \(m.description)", enqueueSync: false)
                        }
                    default:
                        break
                    }
                }
                profile.lastSyncedAt = Date()
                lastError = nil
                onSyncCompleted?()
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

    private func saveServers() {
        if let data = try? JSONEncoder().encode(servers) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    private func loadSavedServers() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([DockerServerEntry].self, from: data) {
            servers = decoded
            if let first = decoded.first {
                selectServer(first.id)
            }
        }
    }
}
