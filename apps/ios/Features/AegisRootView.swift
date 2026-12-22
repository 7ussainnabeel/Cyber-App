import SwiftUI
import AegisCore

public struct AegisRootView: View {
    @StateObject private var state = AegisAppState()
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var activeTab: Int = 0

    public init() {}

    public var body: some View {
        Group {
            if sizeClass == .compact {
                TabView(selection: $activeTab) {
                    NavigationStack {
                        DashboardView(state: state)
                    }
                    .tabItem { Label("Dashboard", systemImage: "square.grid.2x2.fill") }
                    .tag(0)

                    NavigationStack {
                        CybersecurityCenterView(state: state)
                    }
                    .tabItem { Label("Security", systemImage: "shield.lefthalf.filled") }
                    .tag(1)

                    NavigationStack {
                        PasswordVaultView(state: state)
                    }
                    .tabItem { Label("Vault", systemImage: "key.fill") }
                    .tag(2)

                    NavigationStack {
                        ITToolsView()
                    }
                    .tabItem { Label("IT-Tools", systemImage: "wrench.and.screwdriver.fill") }
                    .tag(3)

                    NavigationStack {
                        List {
                            Section("Security & Identity") {
                                moduleRow(.authenticator, subtitle: "TOTP / HOTP & QR")
                                moduleRow(.privacyCrypto, subtitle: "AES-256 File Encryption")
                            }
                            Section("Operations & Collaboration") {
                                moduleRow(.projects, subtitle: "Tasks & Kanban")
                                moduleRow(.itOperations, subtitle: "Assets, Rackline & Helpdesk")
                                moduleRow(.communication, subtitle: "BitChat BLE Mesh")
                            }
                            Section("Developer & Knowledge") {
                                moduleRow(.apiStudio, subtitle: "REST Client & Assertions")
                                moduleRow(.docsAndDiagrams, subtitle: "Markdown & .drawio Canvas")
                                moduleRow(.knowledge, subtitle: "Linux & Programming Reference")
                                moduleRow(.hardwareLab, subtitle: "CoreNFC & BLE GATT")
                            }
                            Section("AI & System") {
                                moduleRow(.aiAssistant, subtitle: "Offline & Ollama RAG")
                                moduleRow(.settings, subtitle: "Docker Servers, Theme & Language")
                            }
                        }
                        .navigationTitle("All Modules")
                    }
                    .tabItem { Label("More", systemImage: "ellipsis.circle.fill") }
                    .tag(4)
                }
            } else {
                NavigationSplitView {
                    List(selection: $state.selectedModule) {
                        Section {
                            HStack(spacing: 10) {
                                AegisLogoView(size: 36, accent: state.accent.color)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("Aegis SecOps").font(.headline)
                                    Text("Unified Platform").font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                        Section("Modules") {
                            ForEach(NavModule.allCases) { mod in
                                Label(mod.rawValue, systemImage: mod.systemImage)
                                    .tag(mod)
                            }
                        }
                    }
                    .navigationTitle("Aegis Platform")
                } detail: {
                    NavigationStack {
                        detailView(for: state.selectedModule ?? .dashboard)
                    }
                }
            }
        }
        .tint(state.accent.color)
        .environment(\.layoutDirection, state.language.layoutDirection)
        .onChange(of: state.selectedModule) { _, newValue in
            guard sizeClass == .compact, let mod = newValue else { return }
            switch mod {
            case .dashboard: activeTab = 0
            case .cybersecurity: activeTab = 1
            case .passwordVault: activeTab = 2
            case .itTools: activeTab = 3
            default: activeTab = 4
            }
        }
    }

    @ViewBuilder
    private func moduleRow(_ mod: NavModule, subtitle: String) -> some View {
        NavigationLink {
            detailView(for: mod)
        } label: {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text(mod.rawValue).font(.body.weight(.medium))
                    Text(subtitle).font(.caption).foregroundStyle(.secondary)
                }
            } icon: {
                Image(systemName: mod.systemImage)
                    .foregroundStyle(state.accent.color)
            }
            .padding(.vertical, 2)
        }
    }

    @ViewBuilder
    private func detailView(for module: NavModule) -> some View {
        switch module {
        case .dashboard: DashboardView(state: state)
        case .cybersecurity: CybersecurityCenterView(state: state)
        case .passwordVault: PasswordVaultView(state: state)
        case .authenticator: AuthenticatorView(state: state)
        case .projects: ProjectManagementView(state: state)
        case .itOperations: ITOperationsAndRacklineView(state: state)
        case .communication: CommunicationAndBitChatView(state: state)
        case .knowledge: KnowledgeCenterView()
        case .docsAndDiagrams: DocsAndDiagramsView(state: state)
        case .itTools: ITToolsView()
        case .apiStudio: APIStudioView(state: state)
        case .hardwareLab: HardwareLabView(state: state)
        case .privacyCrypto: PrivacyCryptoView()
        case .aiAssistant: AIAssistantView(state: state)
        case .settings: AdminSettingsView(state: state)
        }
    }
}
