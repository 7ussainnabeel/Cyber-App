import Foundation

public enum ExecutionCategory: String, Codable, CaseIterable, Sendable {
    case nativeIOS = "Native iOS"
    case nativeAndroid = "Native Android"
    case bothMobile = "Both Mobile Platforms"
    case linuxBackend = "Linux Docker Backend"
    case hybridOptionalBackend = "Local Mobile + Optional Backend"
    case unsupported = "Unsupported"
}

public enum SyncState: String, Codable, Sendable {
    case localOnly = "local_only"
    case pendingPush = "pending_push"
    case synced = "synced"
    case conflict = "conflict"
    case tombstoned = "tombstoned"
}

public enum FeatureStatus: String, Codable, Sendable {
    case fullyOperational = "Fully operational"
    case partiallyOperational = "Partially operational"
    case backendRequired = "Requires Backend"
    case unsupported = "Unsupported"
}

public protocol SharedEntity: Identifiable, Codable, Sendable {
    var id: UUID { get }
    var ownerId: String { get }
    var deviceId: String { get }
    var createdAt: Date { get }
    var updatedAt: Date { get }
    var version: Int { get set }
    var syncState: SyncState { get set }
    var deletedAt: Date? { get set }
    var provenance: String { get }
}

public enum FindingSeverity: String, Codable, CaseIterable, Sendable {
    case critical = "Critical"
    case high = "High"
    case medium = "Medium"
    case low = "Low"
    case info = "Info"
}

public enum FindingStatus: String, Codable, CaseIterable, Sendable {
    case open = "Open"
    case investigating = "Investigating"
    case mitigated = "Mitigated"
    case resolved = "Resolved"
    case falsePositive = "False Positive"
}

public struct SecurityFinding: SharedEntity, Equatable {
    public let id: UUID
    public let ownerId: String
    public let deviceId: String
    public let createdAt: Date
    public var updatedAt: Date
    public var version: Int
    public var syncState: SyncState
    public var deletedAt: Date?
    public let provenance: String

    public var title: String
    public var severity: FindingSeverity
    public var cveId: String?
    public var affectedAsset: String
    public var evidence: String
    public var status: FindingStatus
    public var remediation: String

    public init(
        id: UUID = UUID(),
        ownerId: String = "local-user",
        deviceId: String = "ios-device",
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        version: Int = 1,
        syncState: SyncState = .localOnly,
        deletedAt: Date? = nil,
        provenance: String,
        title: String,
        severity: FindingSeverity,
        cveId: String? = nil,
        affectedAsset: String,
        evidence: String,
        status: FindingStatus = .open,
        remediation: String
    ) {
        self.id = id
        self.ownerId = ownerId
        self.deviceId = deviceId
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.version = version
        self.syncState = syncState
        self.deletedAt = deletedAt
        self.provenance = provenance
        self.title = title
        self.severity = severity
        self.cveId = cveId
        self.affectedAsset = affectedAsset
        self.evidence = evidence
        self.status = status
        self.remediation = remediation
    }
}

public enum TaskPriority: String, Codable, CaseIterable, Sendable {
    case urgent = "Urgent"
    case high = "High"
    case medium = "Medium"
    case low = "Low"
}

public enum TaskColumn: String, Codable, CaseIterable, Sendable {
    case backlog = "Backlog"
    case inProgress = "In Progress"
    case review = "Review"
    case done = "Done"
}

public struct ProjectTask: SharedEntity, Equatable {
    public let id: UUID
    public let ownerId: String
    public let deviceId: String
    public let createdAt: Date
    public var updatedAt: Date
    public var version: Int
    public var syncState: SyncState
    public var deletedAt: Date?
    public let provenance: String

    public var projectName: String
    public var title: String
    public var details: String
    public var column: TaskColumn
    public var priority: TaskPriority
    public var dueDate: Date?
    public var labels: [String]

    public init(
        id: UUID = UUID(),
        ownerId: String = "local-user",
        deviceId: String = "ios-device",
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        version: Int = 1,
        syncState: SyncState = .localOnly,
        deletedAt: Date? = nil,
        provenance: String = "local",
        projectName: String,
        title: String,
        details: String = "",
        column: TaskColumn = .backlog,
        priority: TaskPriority = .medium,
        dueDate: Date? = nil,
        labels: [String] = []
    ) {
        self.id = id
        self.ownerId = ownerId
        self.deviceId = deviceId
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.version = version
        self.syncState = syncState
        self.deletedAt = deletedAt
        self.provenance = provenance
        self.projectName = projectName
        self.title = title
        self.details = details
        self.column = column
        self.priority = priority
        self.dueDate = dueDate
        self.labels = labels
    }
}

public struct InfrastructureAsset: SharedEntity, Equatable {
    public let id: UUID
    public let ownerId: String
    public let deviceId: String
    public let createdAt: Date
    public var updatedAt: Date
    public var version: Int
    public var syncState: SyncState
    public var deletedAt: Date?
    public let provenance: String

    public var assetTag: String
    public var name: String
    public var category: String // Server, Switch, Router, Firewall, UPS, Workstation
    public var rackName: String?
    public var rackUnitStart: Int?
    public var rackUnitHeight: Int?
    public var ipAddress: String?
    public var status: String

    public init(
        id: UUID = UUID(),
        ownerId: String = "local-user",
        deviceId: String = "ios-device",
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        version: Int = 1,
        syncState: SyncState = .localOnly,
        deletedAt: Date? = nil,
        provenance: String = "local",
        assetTag: String,
        name: String,
        category: String,
        rackName: String? = nil,
        rackUnitStart: Int? = nil,
        rackUnitHeight: Int? = nil,
        ipAddress: String? = nil,
        status: String = "Online"
    ) {
        self.id = id
        self.ownerId = ownerId
        self.deviceId = deviceId
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.version = version
        self.syncState = syncState
        self.deletedAt = deletedAt
        self.provenance = provenance
        self.assetTag = assetTag
        self.name = name
        self.category = category
        self.rackName = rackName
        self.rackUnitStart = rackUnitStart
        self.rackUnitHeight = rackUnitHeight
        self.ipAddress = ipAddress
        self.status = status
    }
}

public struct KnowledgeDocument: SharedEntity, Equatable {
    public let id: UUID
    public let ownerId: String
    public let deviceId: String
    public let createdAt: Date
    public var updatedAt: Date
    public var version: Int
    public var syncState: SyncState
    public var deletedAt: Date?
    public let provenance: String

    public var title: String
    public var category: String
    public var markdownBody: String
    public var tags: [String]
    public var isFavorite: Bool

    public init(
        id: UUID = UUID(),
        ownerId: String = "local-user",
        deviceId: String = "ios-device",
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        version: Int = 1,
        syncState: SyncState = .localOnly,
        deletedAt: Date? = nil,
        provenance: String = "local",
        title: String,
        category: String,
        markdownBody: String,
        tags: [String] = [],
        isFavorite: Bool = false
    ) {
        self.id = id
        self.ownerId = ownerId
        self.deviceId = deviceId
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.version = version
        self.syncState = syncState
        self.deletedAt = deletedAt
        self.provenance = provenance
        self.title = title
        self.category = category
        self.markdownBody = markdownBody
        self.tags = tags
        self.isFavorite = isFavorite
    }
}

public struct HelpdeskTicket: SharedEntity, Equatable {
    public let id: UUID
    public let ownerId: String
    public let deviceId: String
    public let createdAt: Date
    public var updatedAt: Date
    public var version: Int
    public var syncState: SyncState
    public var deletedAt: Date?
    public let provenance: String

    public var ticketNumber: String
    public var subject: String
    public var description: String
    public var priority: TaskPriority
    public var status: String
    public var requester: String

    public init(
        id: UUID = UUID(),
        ownerId: String = "local-user",
        deviceId: String = "ios-device",
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        version: Int = 1,
        syncState: SyncState = .localOnly,
        deletedAt: Date? = nil,
        provenance: String = "local",
        ticketNumber: String,
        subject: String,
        description: String,
        priority: TaskPriority = .medium,
        status: String = "Open",
        requester: String = "admin@local"
    ) {
        self.id = id
        self.ownerId = ownerId
        self.deviceId = deviceId
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.version = version
        self.syncState = syncState
        self.deletedAt = deletedAt
        self.provenance = provenance
        self.ticketNumber = ticketNumber
        self.subject = subject
        self.description = description
        self.priority = priority
        self.status = status
        self.requester = requester
    }
}
