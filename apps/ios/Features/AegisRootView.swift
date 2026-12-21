import SwiftUI
import AegisCore

public struct AegisRootView: View {
    @StateObject private var state = AegisAppState()

    public init() {}

    public var body: some View {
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
        .tint(state.accent.color)
        .environment(\.layoutDirection, state.language.layoutDirection)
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
