import Foundation
import SwiftUI
import AegisCore
import AegisSecurity
import AegisPersistence
import AegisSynchronization
import AegisNetworking
import AegisHardware

public enum NavModule: String, CaseIterable, Identifiable, Sendable {
    case dashboard = "Dashboard"
    case cybersecurity = "Cybersecurity"
    case passwordVault = "Password Vault"
    case authenticator = "Authenticator"
    case projects = "Projects"
    case itOperations = "IT & Rackline"
    case communication = "Comms & BitChat"
    case knowledge = "Knowledge Center"
    case docsAndDiagrams = "Docs & Diagrams"
    case itTools = "IT-Tools"
    case apiStudio = "API Studio"
    case hardwareLab = "Hardware Lab"
    case privacyCrypto = "Privacy & Crypto"
    case aiAssistant = "AI Assistant"
    case settings = "Admin & Settings"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .dashboard: return "square.grid.2x2.fill"
        case .cybersecurity: return "shield.lefthalf.filled"
        case .passwordVault: return "key.fill"
        case .authenticator: return "lock.rotation"
        case .projects: return "checklist"
        case .itOperations: return "server.rack"
        case .communication: return "bubble.left.and.bubble.right.fill"
        case .knowledge: return "books.vertical.fill"
        case .docsAndDiagrams: return "doc.richtext.fill"
        case .itTools: return "wrench.and.screwdriver.fill"
        case .apiStudio: return "network"
        case .hardwareLab: return "wave.3.right.circle.fill"
        case .privacyCrypto: return "lock.shield.fill"
        case .aiAssistant: return "sparkles"
        case .settings: return "gearshape.fill"
        }
    }
}

@MainActor
public final class AegisAppState: ObservableObject {
    @Published public var selectedModule: NavModule? = .dashboard
    @Published public var language: AppLanguage = .english
    @Published public var accent: AccentPreset = .cyberCyan
    @Published public var colorSchemePreference: String = "System" // System, Dark, Light
    @Published public var aiEnabled: Bool = true

    @Published public var globalSearchQuery: String = ""
    @Published public var searchResults: [SearchResultItem] = []

    @Published public var findings: [SecurityFinding] = []
    @Published public var tasks: [ProjectTask] = []
    @Published public var assets: [InfrastructureAsset] = []
    @Published public var tickets: [HelpdeskTicket] = []
    @Published public var documents: [KnowledgeDocument] = []
    @Published public var otpAccounts: [OTPAccount] = []

    public let db: LocalDatabase
    public let vault: IsolatedVaultStore
    public let syncEngine: SyncEngine
    public let bitChat: BitChatBLEManager
    public let nfcLab: NFCLabManager
    public let apiEngine: APIStudioEngine

    public init() {
        let database = try! LocalDatabase()
        self.db = database
        self.vault = IsolatedVaultStore()
        self.syncEngine = SyncEngine(db: database)
        self.bitChat = BitChatBLEManager()
        self.nfcLab = NFCLabManager()
        self.apiEngine = APIStudioEngine()
        loadAllFromDatabase()
        seedInitialLocalDataIfEmpty()
        self.syncEngine.onSyncCompleted = { [weak self] in
            self?.loadAllFromDatabase()
        }
    }

    public func loadAllFromDatabase() {
        findings = (try? db.fetchAll(SecurityFinding.self, entityType: "SecurityFinding")) ?? []
        tasks = (try? db.fetchAll(ProjectTask.self, entityType: "ProjectTask")) ?? []
        assets = (try? db.fetchAll(InfrastructureAsset.self, entityType: "InfrastructureAsset")) ?? []
        tickets = (try? db.fetchAll(HelpdeskTicket.self, entityType: "HelpdeskTicket")) ?? []
        documents = (try? db.fetchAll(KnowledgeDocument.self, entityType: "KnowledgeDocument")) ?? []
        syncEngine.refreshPendingCount()
    }

    public func runGlobalSearch() {
        searchResults = (try? db.search(query: globalSearchQuery)) ?? []
    }

    public func addFinding(_ finding: SecurityFinding) {
        try? db.upsert(finding, entityType: "SecurityFinding", title: finding.title, searchText: "\(finding.title) \(finding.affectedAsset) \(finding.cveId ?? "") \(finding.provenance)")
        loadAllFromDatabase()
    }

    public func addTask(_ task: ProjectTask) {
        try? db.upsert(task, entityType: "ProjectTask", title: task.title, searchText: "\(task.projectName) \(task.title) \(task.details)")
        loadAllFromDatabase()
    }

    public func addAsset(_ asset: InfrastructureAsset) {
        try? db.upsert(asset, entityType: "InfrastructureAsset", title: asset.name, searchText: "\(asset.assetTag) \(asset.name) \(asset.category) \(asset.rackName ?? "") \(asset.ipAddress ?? "")")
        loadAllFromDatabase()
    }

    public func addTicket(_ ticket: HelpdeskTicket) {
        try? db.upsert(ticket, entityType: "HelpdeskTicket", title: ticket.subject, searchText: "\(ticket.ticketNumber) \(ticket.subject) \(ticket.description)")
        loadAllFromDatabase()
    }

    public func addDocument(_ doc: KnowledgeDocument) {
        try? db.upsert(doc, entityType: "KnowledgeDocument", title: doc.title, searchText: "\(doc.title) \(doc.category) \(doc.markdownBody)")
        loadAllFromDatabase()
    }

    public func deleteEntity(id: UUID, entityType: String) {
        try? db.tombstoneDelete(id: id, entityType: entityType)
        loadAllFromDatabase()
    }

    private func seedInitialLocalDataIfEmpty() {
        if tasks.isEmpty {
            addTask(ProjectTask(projectName: "Aegis Core", title: "Verify TLS certificate pinning on gateway", details: "Validate production reverse proxy cert chain.", column: .inProgress, priority: .high, labels: ["security", "network"]))
            addTask(ProjectTask(projectName: "Infrastructure", title: "Audit Rack-A1 power redundancy", details: "Confirm dual PSU failover on core switch.", column: .backlog, priority: .medium, labels: ["rackline", "ups"]))
        }
        if assets.isEmpty {
            addAsset(InfrastructureAsset(assetTag: "AST-001", name: "Edge Firewall FW-01", category: "Firewall", rackName: "Rack-A1", rackUnitStart: 42, rackUnitHeight: 1, ipAddress: "10.0.0.1", status: "Online"))
            addAsset(InfrastructureAsset(assetTag: "AST-002", name: "Core Switch SW-01", category: "Switch", rackName: "Rack-A1", rackUnitStart: 40, rackUnitHeight: 1, ipAddress: "10.0.0.2", status: "Online"))
            addAsset(InfrastructureAsset(assetTag: "AST-003", name: "Proxmox Node PVE-01", category: "Server", rackName: "Rack-A1", rackUnitStart: 36, rackUnitHeight: 2, ipAddress: "10.0.10.10", status: "Online"))
        }
        if documents.isEmpty {
            addDocument(KnowledgeDocument(title: "Incident Response Runbook", category: "SecOps", markdownBody: "# Incident Response\n1. Isolate affected host.\n2. Preserve volatile memory & logs.\n3. Escalate in TheHive.", tags: ["ir", "secops"], isFavorite: true))
        }
        if otpAccounts.isEmpty {
            otpAccounts = [
                OTPAccount(issuer: "Aegis Local Demo", accountName: "admin@aegis.local", secretBase32: "JBSWY3DPEHPK3PXP")
            ]
        }
    }
}
