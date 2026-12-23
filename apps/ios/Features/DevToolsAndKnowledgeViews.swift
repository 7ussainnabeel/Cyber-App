import SwiftUI
import AegisCore
import AegisSecurity
import AegisSynchronization
import AegisNetworking

public struct ITToolsView: View {
    @State private var selectedTool = 0
    @State private var input = "Hello Aegis SecOps"
    @State private var cidrInput = "192.168.1.10/24"
    @State private var regexPattern = "[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}"
    @State private var uuids = ITToolsEngine.generateUUIDs(count: 5)

    public init() {}

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Picker("Tool", selection: $selectedTool) {
                    Text("Hashes & Encoders").tag(0)
                    Text("JSON & JWT").tag(1)
                    Text("IPv4 CIDR").tag(2)
                    Text("UUID & Regex").tag(3)
                }
                .pickerStyle(.segmented)

                if selectedTool == 0 {
                    TextEditor(text: $input)
                        .frame(height: 90)
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.secondary.opacity(0.3)))
                    let hashes = ITToolsEngine.hashes(for: input)
                    ForEach(hashes.keys.sorted(), id: \.self) { k in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(k).font(.caption.bold())
                            Text(hashes[k] ?? "").font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                        }
                    }
                    Divider()
                    Text("Base64: \(ITToolsEngine.base64Encode(input))")
                        .font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                    Text("URL Encoded: \(ITToolsEngine.urlEncode(input))")
                        .font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                } else if selectedTool == 1 {
                    TextEditor(text: $input)
                        .frame(height: 110)
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.secondary.opacity(0.3)))
                    if case .success(let pretty) = ITToolsEngine.formatJSON(input, pretty: true) {
                        Text("Formatted JSON").font(.caption.bold())
                        Text(pretty).font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                    } else if let jwt = ITToolsEngine.decodeJWT(input) {
                        Text("JWT Header").font(.caption.bold())
                        Text(jwt.headerJSON).font(.system(.caption, design: .monospaced))
                        Text("JWT Payload").font(.caption.bold())
                        Text(jwt.payloadJSON).font(.system(.caption, design: .monospaced))
                    } else {
                        Text("Paste valid JSON or a 3-part JWT above.").font(.caption).foregroundStyle(.secondary)
                    }
                } else if selectedTool == 2 {
                    TextField("CIDR (e.g. 10.20.30.5/24)", text: $cidrInput)
                        .textFieldStyle(.roundedBorder)
                    if let sub = ITToolsEngine.calculateIPv4Subnet(cidrInput) {
                        LabeledContent("Network", value: sub.networkAddress)
                        LabeledContent("Broadcast", value: sub.broadcastAddress)
                        LabeledContent("Netmask", value: sub.netmask)
                        LabeledContent("First Usable", value: sub.firstUsable)
                        LabeledContent("Last Usable", value: sub.lastUsable)
                        LabeledContent("Usable Hosts", value: "\(sub.usableHosts)")
                    } else {
                        Text("Invalid CIDR notation").foregroundStyle(.red).font(.caption)
                    }
                } else {
                    Button("Regenerate UUIDs") { uuids = ITToolsEngine.generateUUIDs(count: 5) }
                        .buttonStyle(.borderedProminent)
                    ForEach(uuids, id: \.self) { id in
                        Text(id).font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                    }
                    Divider()
                    TextField("Regex Pattern", text: $regexPattern).textFieldStyle(.roundedBorder)
                    TextField("Test Text", text: $input).textFieldStyle(.roundedBorder)
                    let matches = ITToolsEngine.regexMatches(pattern: regexPattern, in: input)
                    Text("Matches (\(matches.count)): \(matches.joined(separator: ", "))")
                        .font(.caption)
                }
            }
            .padding()
        }
        .navigationTitle("IT-Tools (Offline)")
    }
}

public struct APIStudioView: View {
    @ObservedObject var state: AegisAppState
    @State private var spec = APIRequestSpec()
    @State private var response: APIResponseSnapshot?
    @State private var isLoading = false
    @State private var curlImport = ""

    public init(state: AegisAppState) { self.state = state }

    public var body: some View {
        Form {
            Section("Request") {
                Picker("Method", selection: $spec.method) {
                    ForEach(HTTPMethodType.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                TextField("URL", text: $spec.urlString)
                Picker("Auth", selection: $spec.authType) {
                    ForEach(APIAuthType.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                if spec.authType != .none {
                    SecureField("Credential / Token", text: $spec.authValue)
                }
                if spec.method != .GET && spec.method != .HEAD {
                    TextEditor(text: $spec.body).frame(height: 80)
                }
                Button(isLoading ? "Sending..." : "Send Request") {
                    isLoading = true
                    Task {
                        response = await state.apiEngine.execute(spec)
                        isLoading = false
                    }
                }
                .disabled(isLoading)
            }

            Section("Import cURL") {
                TextField("Paste curl -X POST ...", text: $curlImport)
                Button("Import cURL") {
                    if let parsed = APIStudioEngine.parseCurlCommand(curlImport) {
                        spec = parsed
                        curlImport = ""
                    }
                }
            }

            if let response {
                Section("Response (\(response.statusCode) • \(String(format: "%.0fms", response.durationMs)) • \(response.byteCount) B)") {
                    if let err = response.errorMessage {
                        Text(err).foregroundStyle(.red)
                    }
                    ForEach(response.assertionResults) { a in
                        HStack {
                            Image(systemName: a.passed ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .foregroundStyle(a.passed ? .green : .red)
                            Text(a.description)
                            Spacer()
                            Text(a.actual).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Text(response.prettyBody)
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                }
            }
        }
        .navigationTitle("API Studio")
    }
}

public struct KnowledgeCenterView: View {
    @State private var query = ""

    public init() {}

    public var body: some View {
        List {
            ForEach(filtered) { entry in
                NavigationLink {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text(entry.category).font(.caption.bold()).padding(.horizontal, 8).padding(.vertical, 4)
                                    .background(Color.accentColor.opacity(0.15), in: Capsule())
                                Text(entry.difficulty).font(.caption).foregroundStyle(.secondary)
                            }
                            if entry.isDestructive {
                                Label("Destructive Command Warning", systemImage: "exclamationmark.triangle.fill")
                                    .font(.subheadline.bold())
                                    .foregroundStyle(.red)
                            }
                            Text(entry.summary)
                            Text("Syntax").font(.headline)
                            Text(entry.syntax).font(.system(.body, design: .monospaced)).padding(8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
                                .textSelection(.enabled)
                            Text("Examples").font(.headline)
                            ForEach(entry.examples, id: \.self) { ex in
                                Text(ex).font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                            }
                            Text("Security Note").font(.headline)
                            Text(entry.securityNote).font(.caption).foregroundStyle(.secondary)
                        }
                        .padding()
                    }
                    .navigationTitle(entry.title)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(entry.title).font(.headline)
                            if entry.isDestructive {
                                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red)
                            }
                        }
                        Text("\(entry.category) • \(entry.tags.joined(separator: ", "))")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .searchable(text: $query, prompt: "Search Linux, Swift, Kotlin, Python...")
        .navigationTitle("Knowledge Center")
    }

    private var filtered: [ReferenceEntry] {
        if query.isEmpty { return KnowledgeCatalog.entries }
        return KnowledgeCatalog.entries.filter {
            $0.title.localizedCaseInsensitiveContains(query) ||
            $0.summary.localizedCaseInsensitiveContains(query) ||
            $0.tags.contains(where: { $0.localizedCaseInsensitiveContains(query) })
        }
    }
}

public struct DocsAndDiagramsView: View {
    @ObservedObject var state: AegisAppState
    @State private var tab = 0
    @State private var diagram = DiagramDocumentModel.sampleInfrastructure()
    @State private var exportedXML = ""
    @State private var showAddDoc = false
    @State private var newDocTitle = ""
    @State private var newDocCategory = "Runbook"
    @State private var newDocBody = ""
    @State private var editingDoc: KnowledgeDocument?

    public init(state: AegisAppState) { self.state = state }

    public var body: some View {
        VStack(spacing: 0) {
            Picker("Mode", selection: $tab) {
                Text("Diagram Studio (Canvas)").tag(0)
                Text("Documents (\(state.documents.count))").tag(1)
            }
            .pickerStyle(.segmented)
            .padding()

            if tab == 0 {
                Canvas { context, _ in
                    for edge in diagram.edges {
                        if let s = diagram.nodes.first(where: { $0.id == edge.sourceId }),
                           let t = diagram.nodes.first(where: { $0.id == edge.targetId }) {
                            var path = Path()
                            path.move(to: CGPoint(x: s.x + s.width / 2, y: s.y + s.height / 2))
                            path.addLine(to: CGPoint(x: t.x + t.width / 2, y: t.y + t.height / 2))
                            context.stroke(path, with: .color(.secondary), lineWidth: 2)
                        }
                    }
                    for node in diagram.nodes {
                        let rect = CGRect(x: node.x, y: node.y, width: node.width, height: node.height)
                        context.fill(Path(roundedRect: rect, cornerRadius: 10), with: .color(state.accent.color.opacity(0.25)))
                        context.stroke(Path(roundedRect: rect, cornerRadius: 10), with: .color(state.accent.color), lineWidth: 2)
                        context.draw(Text(node.label).font(.caption.bold()), at: CGPoint(x: rect.midX, y: rect.midY))
                    }
                }
                .frame(minHeight: 360)
                .background(Color.secondary.opacity(0.05))

                HStack {
                    Button("Add Node") {
                        let n = DiagramNode(kind: .server, label: "Node \(diagram.nodes.count + 1)", x: Double.random(in: 40...240), y: Double.random(in: 60...280))
                        diagram.nodes.append(n)
                    }
                    Button("Export .drawio XML") {
                        exportedXML = diagram.exportDrawioXML()
                    }
                }
                .padding()

                if !exportedXML.isEmpty {
                    ScrollView {
                        Text(exportedXML).font(.system(.caption2, design: .monospaced)).padding()
                    }.frame(maxHeight: 140)
                }
            } else {
                List {
                    ForEach(state.documents) { doc in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(doc.title).font(.headline)
                                Spacer()
                                Button {
                                    editingDoc = doc
                                } label: {
                                    Image(systemName: "pencil.circle")
                                        .font(.title3)
                                        .frame(minWidth: 44, minHeight: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.borderless)
                            }
                            Text("\(doc.category) • \(doc.markdownBody)")
                                .font(.caption).foregroundStyle(.secondary).lineLimit(3)
                        }
                    }
                    .onDelete { offsets in
                        for idx in offsets {
                            state.deleteEntity(id: state.documents[idx].id, entityType: "KnowledgeDocument")
                        }
                    }
                }
            }
        }
        .navigationTitle("Docs & Diagram Studio")
        .toolbar {
            if tab == 1 {
                Button { showAddDoc = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showAddDoc) {
            NavigationStack {
                Form {
                    TextField("Document Title", text: $newDocTitle)
                    TextField("Category", text: $newDocCategory)
                    TextField("Markdown Content", text: $newDocBody, axis: .vertical).lineLimit(4...10)
                }
                .navigationTitle("New Document")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showAddDoc = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            state.addDocument(KnowledgeDocument(title: newDocTitle, category: newDocCategory, markdownBody: newDocBody))
                            newDocTitle = ""; newDocBody = ""
                            showAddDoc = false
                        }
                        .disabled(newDocTitle.isEmpty)
                    }
                }
            }
        }
        .sheet(item: $editingDoc) { doc in
            EditDocumentSheet(doc: doc) { updated in
                state.addDocument(updated)
            } onDelete: {
                state.deleteEntity(id: doc.id, entityType: "KnowledgeDocument")
            }
        }
    }
}

private struct EditDocumentSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: KnowledgeDocument
    let onSave: (KnowledgeDocument) -> Void
    let onDelete: () -> Void

    init(doc: KnowledgeDocument, onSave: @escaping (KnowledgeDocument) -> Void, onDelete: @escaping () -> Void) {
        _draft = State(initialValue: doc)
        self.onSave = onSave
        self.onDelete = onDelete
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Title", text: $draft.title)
                TextField("Category", text: $draft.category)
                TextField("Markdown Body", text: $draft.markdownBody, axis: .vertical).lineLimit(5...12)
                Section {
                    Button("Delete Document", role: .destructive) {
                        onDelete()
                        dismiss()
                    }
                }
            }
            .navigationTitle("Edit Document")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        draft.version += 1
                        draft.updatedAt = Date()
                        onSave(draft)
                        dismiss()
                    }
                    .disabled(draft.title.isEmpty)
                }
            }
        }
    }
}

public struct PrivacyCryptoView: View {
    @State private var plainText = "Confidential incident notes"
    @State private var passphrase = "strong-local-passphrase"
    @State private var cipherBase64 = ""
    @State private var status = ""

    public init() {}

    public var body: some View {
        Form {
            Section("Native AES-256-GCM File/Payload Encryption") {
                TextField("Plaintext", text: $plainText)
                SecureField("Passphrase", text: $passphrase)
                Button("Encrypt (PBKDF2 + AES-256-GCM)") {
                    let engine = CryptoEngine()
                    let salt = Data("aegis-salt-v1".utf8)
                    if let key = try? engine.deriveKeyPBKDF2(password: passphrase, salt: salt),
                       let enc = try? engine.encryptAESGCM(plaintext: Data(plainText.utf8), key: key) {
                        cipherBase64 = enc.base64EncodedString()
                        status = "Encrypted (\(enc.count) bytes)"
                    }
                }
                if !cipherBase64.isEmpty {
                    Text(cipherBase64).font(.system(.caption2, design: .monospaced)).textSelection(.enabled)
                }
                if !status.isEmpty {
                    Text(status).font(.caption).foregroundStyle(.green)
                }
            }
            Section("Platform Limitations") {
                Text("VeraCrypt block-device mounting requires desktop/Linux backend; iOS uses native CryptoKit AES-256-GCM and ChaCha20-Poly1305.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Privacy & Encryption")
    }
}

public struct AIAssistantView: View {
    @ObservedObject var state: AegisAppState
    @State private var prompt = ""
    @State private var messages: [(role: String, text: String)] = [
        ("Assistant", "Aegis AI ready. Vault secrets, private keys, and TOTP seeds are strictly excluded from AI context.")
    ]

    public init(state: AegisAppState) { self.state = state }

    public var body: some View {
        VStack {
            if !state.aiEnabled {
                ContentUnavailableView("AI Assistant Disabled", systemImage: "sparkles.slash", description: Text("Enable AI in Admin & Settings."))
            } else {
                List(Array(messages.enumerated()), id: \.offset) { _, m in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(m.role).font(.caption.bold()).foregroundStyle(state.accent.color)
                        Text(m.text).font(.body)
                    }
                }
                HStack {
                    TextField("Ask Linux, SecOps, API, or Knowledge question...", text: $prompt)
                        .textFieldStyle(.roundedBorder)
                    Button("Ask") {
                        let q = prompt
                        prompt = ""
                        messages.append(("You", q))
                        let hits = KnowledgeCatalog.entries.filter {
                            $0.title.localizedCaseInsensitiveContains(q) || $0.tags.contains(where: { q.localizedCaseInsensitiveContains($0) })
                        }
                        if let first = hits.first {
                            messages.append(("Assistant (Local Knowledge)", "\(first.title): \(first.summary)\nSyntax: \(first.syntax)"))
                        } else if state.syncEngine.connectionState == .connected {
                            messages.append(("Assistant", "Ready to query Ollama/Qdrant RAG on paired backend."))
                        } else {
                            messages.append(("Assistant (Offline)", "Offline mode: searched local Knowledge Center (no matching entry). Connect Ollama backend for full LLM inference."))
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(prompt.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .padding()
            }
        }
        .navigationTitle("AI Assistant")
    }
}

public struct AdminSettingsView: View {
    @ObservedObject var state: AegisAppState
    @State private var showAddServer = false
    @State private var newServerName = ""
    @State private var newServerURL = ""
    @State private var newServerToken = ""
    @State private var editingServer: DockerServerEntry?

    public init(state: AegisAppState) {
        self.state = state
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Brand Card
                HStack(spacing: 12) {
                    AegisLogoView(size: 48, accent: state.accent.color)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Aegis SecOps")
                            .font(.headline)
                        Text("Unified Native IT & Cybersecurity Platform")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding()
                .background(Color.secondary.opacity(0.10), in: RoundedRectangle(cornerRadius: 14))

                // Appearance & Localization Card
                VStack(alignment: .leading, spacing: 12) {
                    Text("Appearance & Localization")
                        .font(.headline)
                    HStack {
                        Text("Language")
                        Spacer()
                        Picker("Language", selection: $state.language) {
                            ForEach(AppLanguage.allCases) { Text($0.displayName).tag($0) }
                        }
                        .pickerStyle(.menu)
                    }
                    Divider()
                    HStack {
                        Text("Accent Color")
                        Spacer()
                        Picker("Accent Color", selection: $state.accent) {
                            ForEach(AccentPreset.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.menu)
                    }
                    Divider()
                    Toggle("Enable AI Assistant", isOn: $state.aiEnabled)
                }
                .padding()
                .background(Color.secondary.opacity(0.10), in: RoundedRectangle(cornerRadius: 14))

                // Docker Backend Servers Card
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Docker Backend Servers (\(state.syncEngine.servers.count))")
                            .font(.headline)
                        Spacer()
                        Button {
                            showAddServer = true
                        } label: {
                            Label("Add", systemImage: "plus.circle.fill")
                                .font(.subheadline.bold())
                                .padding(.horizontal, 12)
                                .frame(minHeight: 40)
                        }
                        .buttonStyle(.borderedProminent)
                    }

                    if state.syncEngine.servers.isEmpty {
                        Text("No Docker servers added yet. Tap Add to connect your server.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(state.syncEngine.servers) { srv in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(srv.name).font(.headline)
                                    if state.syncEngine.selectedServerId == srv.id {
                                        Text("Active")
                                            .font(.caption2.bold())
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3)
                                            .background(state.accent.color.opacity(0.22), in: Capsule())
                                    }
                                    Spacer()
                                }
                                Text(srv.serverURL).font(.caption).foregroundStyle(.secondary)
                                Text("Profiles: \(srv.enabledProfiles.joined(separator: ", "))")
                                    .font(.caption2).foregroundStyle(.secondary)

                                HStack(spacing: 10) {
                                    Button {
                                        state.syncEngine.selectServer(srv.id)
                                        Task { await state.syncEngine.checkHealth() }
                                    } label: {
                                        Text("Test / Use")
                                            .frame(maxWidth: .infinity, minHeight: 44)
                                    }
                                    .buttonStyle(.borderedProminent)

                                    Button {
                                        editingServer = srv
                                    } label: {
                                        Text("Edit")
                                            .frame(maxWidth: .infinity, minHeight: 44)
                                    }
                                    .buttonStyle(.bordered)
                                }
                            }
                            .padding(12)
                            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                        }
                    }

                    if !state.syncEngine.profile.serverURL.isEmpty {
                        Divider()
                        HStack {
                            Text("Status").font(.subheadline)
                            Spacer()
                            if state.syncEngine.isBusy {
                                ProgressView().padding(.trailing, 4)
                            }
                            Text(state.syncEngine.connectionState.rawValue)
                                .font(.caption.bold())
                                .foregroundStyle(state.syncEngine.connectionState == .connected ? .green : .orange)
                        }
                        HStack {
                            Text("Pairing").font(.subheadline)
                            Spacer()
                            Text(state.syncEngine.profile.isPaired ? "Paired" : "Not Paired")
                                .font(.caption.bold())
                                .foregroundStyle(state.syncEngine.profile.isPaired ? .green : .secondary)
                        }
                        if let err = state.syncEngine.lastError {
                            Text(err).font(.caption).foregroundStyle(.red)
                        }

                        VStack(spacing: 10) {
                            Button {
                                Task { await state.syncEngine.checkHealth() }
                            } label: {
                                Label("Test Connection (/health)", systemImage: "antenna.radiowaves.left.and.right")
                                    .frame(maxWidth: .infinity, minHeight: 48)
                            }
                            .buttonStyle(.bordered)
                            .disabled(state.syncEngine.isBusy)

                            Button {
                                Task { await state.syncEngine.pairSelectedServer() }
                            } label: {
                                Label(
                                    state.syncEngine.profile.isPaired ? "Re-Pair This Device" : "Pair This Device",
                                    systemImage: "link.badge.plus"
                                )
                                .frame(maxWidth: .infinity, minHeight: 48)
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(state.syncEngine.isBusy)

                            Button {
                                Task { await state.syncEngine.syncNow() }
                            } label: {
                                Label("Sync Pending (\(state.syncEngine.pendingCount))", systemImage: "arrow.triangle.2.circlepath")
                                    .frame(maxWidth: .infinity, minHeight: 48)
                            }
                            .buttonStyle(.bordered)
                            .disabled(state.syncEngine.isBusy)

                            Button(role: .destructive) {
                                state.syncEngine.disconnect()
                            } label: {
                                Label("Disconnect", systemImage: "xmark.circle")
                                    .frame(maxWidth: .infinity, minHeight: 48)
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
                .padding()
                .background(Color.secondary.opacity(0.10), in: RoundedRectangle(cornerRadius: 14))
            }
            .padding()
            .padding(.bottom, 32)
        }
        .navigationTitle("Admin & Settings")
        .sheet(isPresented: $showAddServer) {
            NavigationStack {
                Form {
                    TextField("Server Name (e.g. Proxmox VM)", text: $newServerName)
                    TextField("Server URL (http://host:8443)", text: $newServerURL)
                        #if os(iOS)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        #endif
                    SecureField("Pairing Token", text: $newServerToken)
                }
                .navigationTitle("Add Docker Server")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showAddServer = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Add") {
                            state.syncEngine.addServer(name: newServerName, urlString: newServerURL, pairingToken: newServerToken)
                            Task { await state.syncEngine.checkHealth() }
                            newServerName = ""
                            newServerURL = ""
                            newServerToken = ""
                            showAddServer = false
                        }
                        .disabled(newServerURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
        }
        .sheet(item: $editingServer) { srv in
            EditDockerServerSheet(server: srv) { name, url, token in
                state.syncEngine.updateServer(id: srv.id, name: name, urlString: url, pairingToken: token)
                Task { await state.syncEngine.checkHealth() }
            } onDelete: {
                state.syncEngine.removeServer(id: srv.id)
            }
        }
    }
}

private struct EditDockerServerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var url: String
    @State private var token: String
    let onSave: (String, String, String) -> Void
    let onDelete: () -> Void

    init(server: DockerServerEntry, onSave: @escaping (String, String, String) -> Void, onDelete: @escaping () -> Void) {
        _name = State(initialValue: server.name)
        _url = State(initialValue: server.serverURL)
        _token = State(initialValue: server.pairingToken)
        self.onSave = onSave
        self.onDelete = onDelete
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Docker Server") {
                    TextField("Server Name", text: $name)
                    TextField("Server URL (https://host:8443)", text: $url)
                        #if os(iOS)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        #endif
                    SecureField("Pairing Token", text: $token)
                }
                Section {
                    Button("Delete Server", role: .destructive) {
                        onDelete()
                        dismiss()
                    }
                }
            }
            .navigationTitle("Edit Docker Server")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save & Test") {
                        onSave(name, url, token)
                        dismiss()
                    }
                    .disabled(url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
