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
                        List(NavModule.allCases) { mod in
                            NavigationLink {
                                detailView(for: mod)
                            } label: {
                                Label(mod.rawValue, systemImage: mod.systemImage)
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
