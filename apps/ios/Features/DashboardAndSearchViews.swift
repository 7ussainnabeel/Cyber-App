import SwiftUI
import AegisCore
import AegisSynchronization

public struct DashboardView: View {
    @ObservedObject var state: AegisAppState

    public init(state: AegisAppState) {
        self.state = state
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Global Search Bar
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField(
                        L10n.text("Search tasks, assets, docs, findings...", ar: "ابحث في المهام والأصول والمستندات...", lang: state.language),
                        text: $state.globalSearchQuery
                    )
                    .textFieldStyle(.plain)
                    .onChange(of: state.globalSearchQuery) { _, _ in
                        state.runGlobalSearch()
                    }
                    if !state.globalSearchQuery.isEmpty {
                        Button {
                            state.globalSearchQuery = ""
                            state.searchResults = []
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(12)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))

                if !state.searchResults.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L10n.text("Search Results", ar: "نتائج البحث", lang: state.language))
                            .font(.headline)
                        ForEach(state.searchResults) { item in
                            HStack {
                                Text(item.entityType)
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(state.accent.color.opacity(0.2), in: Capsule())
                                VStack(alignment: .leading) {
                                    Text(item.title).font(.subheadline.bold())
                                    Text(item.snippet).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer()
                            }
                            .padding(8)
                            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }

                // Connection & Offline Status Banner
                HStack(spacing: 12) {
                    Circle()
                        .fill(state.syncEngine.connectionState == .connected ? Color.green : Color.orange)
                        .frame(width: 10, height: 10)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.text("Backend Status", ar: "حالة الخادم", lang: state.language))
                            .font(.caption).foregroundStyle(.secondary)
                        Text(state.syncEngine.connectionState.rawValue)
                            .font(.subheadline.bold())
                    }
                    Spacer()
                    Text("\(state.syncEngine.pendingCount) pending sync")
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.secondary.opacity(0.15), in: Capsule())
                }
                .padding()
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))

                // Metric Cards Grid
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 155), spacing: 12)], spacing: 12) {
                    MetricCard(title: L10n.text("Security Findings", ar: "النتائج الأمنية", lang: state.language), value: "\(state.findings.count)", icon: "shield.lefthalf.filled", color: .red) {
                        state.selectedModule = .cybersecurity
                    }
                    MetricCard(title: L10n.text("Active Tasks", ar: "المهام النشطة", lang: state.language), value: "\(state.tasks.filter { $0.column != .done }.count)", icon: "checklist", color: state.accent.color) {
                        state.selectedModule = .projects
                    }
                    MetricCard(title: L10n.text("Infra Assets", ar: "أصول البنية", lang: state.language), value: "\(state.assets.count)", icon: "server.rack", color: .green) {
                        state.selectedModule = .itOperations
                    }
                    MetricCard(title: L10n.text("Knowledge Docs", ar: "المستندات", lang: state.language), value: "\(state.documents.count)", icon: "doc.richtext", color: .indigo) {
                        state.selectedModule = .docsAndDiagrams
                    }
                    MetricCard(title: L10n.text("TOTP Accounts", ar: "رموز المصادقة", lang: state.language), value: "\(state.otpAccounts.count)", icon: "lock.rotation", color: .orange) {
                        state.selectedModule = .authenticator
                    }
                    MetricCard(title: L10n.text("BitChat Peers", ar: "أقران BitChat", lang: state.language), value: "\(state.bitChat.discoveredPeers.count)", icon: "antenna.radiowaves.left.and.right", color: .teal) {
                        state.selectedModule = .communication
                    }
                }

                // Quick Actions
                Text(L10n.text("Quick Launch", ar: "وصول سريع", lang: state.language))
                    .font(.headline)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 10)], spacing: 10) {
                    ForEach([NavModule.itTools, .apiStudio, .passwordVault, .hardwareLab, .knowledge, .aiAssistant]) { mod in
                        Button {
                            state.selectedModule = mod
                        } label: {
                            HStack {
                                Image(systemName: mod.systemImage)
                                Text(mod.rawValue).font(.caption.bold())
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(state.accent.color.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding()
        }
        .navigationTitle("Aegis SecOps")
    }
}

private struct MetricCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: icon)
                        .foregroundStyle(color)
                    Spacer()
                    Text(value)
                        .font(.title2.bold())
                }
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }
}
