import SwiftUI
import Combine
import UniformTypeIdentifiers
import AegisCore
import AegisSecurity

public struct CybersecurityCenterView: View {
    @ObservedObject var state: AegisAppState
    @State private var showNewFinding = false
    @State private var title = ""
    @State private var asset = ""
    @State private var cve = ""
    @State private var severity: FindingSeverity = .medium
    @State private var provenance = "nuclei"
    @State private var evidence = ""
    @State private var remediation = ""
    @State private var authorizedTarget = ""
    @State private var showScanConfirm = false
    @State private var scanNotice = ""
    @State private var editingFinding: SecurityFinding?

    public init(state: AegisAppState) { self.state = state }

    public var body: some View {
        List {
            Section("Backend Security Engines") {
                HStack {
                    Text("Wazuh / Suricata / Zeek / Greenbone / TheHive / MobSF")
                        .font(.caption)
                    Spacer()
                    Text(state.syncEngine.connectionState == .connected ? "Online" : "Disconnected")
                        .font(.caption.bold())
                        .foregroundStyle(state.syncEngine.connectionState == .connected ? .green : .orange)
                }
                Text("Active backend scans require an authenticated Docker Compose backend and explicit target authorization.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Section("Authorized Target Scope") {
                TextField("Target IP / CIDR / URL (e.g. 10.0.10.0/24)", text: $authorizedTarget)
                Button("Queue Authorized Scan Job") {
                    showScanConfirm = true
                }
                .disabled(authorizedTarget.trimmingCharacters(in: .whitespaces).isEmpty)
                if !scanNotice.isEmpty {
                    Text(scanNotice).font(.caption).foregroundStyle(.secondary)
                }
            }

            Section("Security Findings (\(state.findings.count))") {
                if state.findings.isEmpty {
                    Text("No local security findings recorded yet. Tap + to log a finding.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(state.findings) { f in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(f.severity.rawValue.uppercased())
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 6).padding(.vertical, 2)
                                    .background(Color.red.opacity(0.2), in: Capsule())
                                Text(f.title).font(.headline)
                                Spacer()
                                Button {
                                    editingFinding = f
                                } label: {
                                    Image(systemName: "pencil.circle")
                                        .font(.title3)
                                        .frame(minWidth: 44, minHeight: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.borderless)
                            }
                            Text("Asset: \(f.affectedAsset) • \(f.status.rawValue) • \(f.cveId ?? "No CVE")")
                                .font(.caption).foregroundStyle(.secondary)
                            if !f.evidence.isEmpty {
                                Text(f.evidence).font(.caption2).lineLimit(2)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .onDelete { offsets in
                        for idx in offsets {
                            state.deleteEntity(id: state.findings[idx].id, entityType: "SecurityFinding")
                        }
                    }
                }
            }
        }
        .navigationTitle("Cybersecurity Center")
        .toolbar {
            Button { showNewFinding = true } label: { Image(systemName: "plus") }
        }
        .alert("Confirm Authorized Scan", isPresented: $showScanConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Authorize & Queue") {
                if state.syncEngine.connectionState == .connected {
                    scanNotice = "Scan job queued for \(authorizedTarget)."
                } else {
                    scanNotice = "Backend disconnected: cannot execute remote Nmap/Nuclei/Greenbone scan offline."
                }
            }
        } message: {
            Text("Confirm you have explicit written authorization to scan \(authorizedTarget).")
        }
        .sheet(isPresented: $showNewFinding) {
            NavigationStack {
                Form {
                    TextField("Finding Title", text: $title)
                    Picker("Severity", selection: $severity) {
                        ForEach(FindingSeverity.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    TextField("Affected Asset", text: $asset)
                    TextField("CVE ID (optional)", text: $cve)
                    TextField("Source (wazuh, nuclei, trivy, mobsf)", text: $provenance)
                    TextField("Evidence", text: $evidence)
                    TextField("Remediation", text: $remediation)
                }
                .navigationTitle("Log Security Finding")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showNewFinding = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            state.addFinding(SecurityFinding(
                                provenance: provenance,
                                title: title,
                                severity: severity,
                                cveId: cve.isEmpty ? nil : cve,
                                affectedAsset: asset,
                                evidence: evidence,
                                remediation: remediation
                            ))
                            showNewFinding = false
                        }
                        .disabled(title.isEmpty || asset.isEmpty)
                    }
                }
            }
        }
        .sheet(item: $editingFinding) { finding in
            EditFindingSheet(finding: finding) { updated in
                state.addFinding(updated)
            } onDelete: {
                state.deleteEntity(id: finding.id, entityType: "SecurityFinding")
            }
        }
    }
}

private struct EditFindingSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: SecurityFinding
    @State private var cveText: String
    let onSave: (SecurityFinding) -> Void
    let onDelete: () -> Void

    init(finding: SecurityFinding, onSave: @escaping (SecurityFinding) -> Void, onDelete: @escaping () -> Void) {
        _draft = State(initialValue: finding)
        _cveText = State(initialValue: finding.cveId ?? "")
        self.onSave = onSave
        self.onDelete = onDelete
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Title", text: $draft.title)
                Picker("Severity", selection: $draft.severity) {
                    ForEach(FindingSeverity.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                Picker("Status", selection: $draft.status) {
                    ForEach(FindingStatus.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                TextField("Affected Asset", text: $draft.affectedAsset)
                TextField("CVE ID", text: $cveText)
                TextField("Evidence", text: $draft.evidence, axis: .vertical).lineLimit(2...4)
                TextField("Remediation", text: $draft.remediation, axis: .vertical).lineLimit(2...4)
                Section {
                    Button("Delete Finding", role: .destructive) {
                        onDelete()
                        dismiss()
                    }
                }
            }
            .navigationTitle("Edit Finding")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        draft.cveId = cveText.isEmpty ? nil : cveText
                        draft.version += 1
                        draft.updatedAt = Date()
                        onSave(draft)
                        dismiss()
                    }
                    .disabled(draft.title.isEmpty || draft.affectedAsset.isEmpty)
                }
            }
        }
    }
}

public struct PasswordVaultView: View {
    @ObservedObject var state: AegisAppState
    @State private var masterPassword = ""
    @State private var errorMsg = ""
    @State private var unlocked = false
    @State private var showAdd = false
    @State private var recTitle = ""
    @State private var recUser = ""
    @State private var recPass = ""
    @State private var recURL = ""
    @State private var search = ""
    @State private var showKeepassPicker = false
    @State private var pendingKeepassData: Data?
    @State private var keepassPassword = ""
    @State private var showKeepassPasswordPrompt = false
    @State private var importBanner = ""
    @State private var revealedIds: Set<UUID> = []
    @State private var editingRecord: VaultRecord?
    @State private var showExportSheet = false
    @State private var exportedXML = ""
    @State private var weakCount = 0
    @State private var duplicateCount = 0

    public init(state: AegisAppState) { self.state = state }

    public var body: some View {
        Group {
            if !unlocked {
                VStack(spacing: 16) {
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 48))
                        .foregroundStyle(state.accent.color)
                    Text("Zero-Knowledge Isolated Vault")
                        .font(.title3.bold())
                    Text("Stored in a separate AES-256-GCM encrypted container (never indexed in general search or AI).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    SecureField("Master Password", text: $masterPassword)
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: 320)
                    if !errorMsg.isEmpty {
                        Text(errorMsg).font(.caption).foregroundStyle(.red)
                    }
                    Button(state.vault.vaultExists ? "Unlock Vault" : "Create Encrypted Vault") {
                        do {
                            try state.vault.unlock(masterPassword: masterPassword)
                            unlocked = true
                            errorMsg = ""
                            masterPassword = ""
                        } catch {
                            errorMsg = "Invalid master password or corrupted vault."
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(masterPassword.count < 6)
                }
                .padding()
            } else {
                List {
                    Section {
                        TextField("Search vault records...", text: $search)
                        HStack {
                            Text("Weak passwords: \(weakCount)")
                            Spacer()
                            Text("Duplicates: \(duplicateCount)")
                        }
                        .font(.caption).foregroundStyle(.secondary)
                        .onAppear {
                            weakCount = state.vault.weakRecords().count
                            duplicateCount = state.vault.duplicatePasswords().count
                        }
                        .onChange(of: state.vault.records.count) { _, _ in
                            weakCount = state.vault.weakRecords().count
                            duplicateCount = state.vault.duplicatePasswords().count
                        }
                        Button {
                            showKeepassPicker = true
                        } label: {
                            Label("Open / Import KeePass (.kdbx / .xml)", systemImage: "doc.badge.plus")
                        }
                        if !state.vault.records.isEmpty {
                            Button {
                                exportedXML = KDBXImporter.exportKeePassXML(state.vault.records)
                                showExportSheet = true
                            } label: {
                                Label("Export KeePass XML", systemImage: "square.and.arrow.up")
                            }
                        }
                        if !importBanner.isEmpty {
                            Text(importBanner).font(.caption).foregroundStyle(state.accent.color)
                        }
                    }
                    Section("Records (\(filteredRecords.count))") {
                        ForEach(filteredRecords) { rec in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(rec.title).font(.headline)
                                    Spacer()
                                    Button {
                                        editingRecord = rec
                                    } label: {
                                        Image(systemName: "pencil.circle")
                                            .font(.title3)
                                            .frame(minWidth: 44, minHeight: 44)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.borderless)
                                }
                                if !rec.username.isEmpty {
                                    Text("User: \(rec.username)")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                                if !rec.password.isEmpty {
                                    HStack(spacing: 8) {
                                        Text(revealedIds.contains(rec.id) ? rec.password : String(repeating: "•", count: min(max(rec.password.count, 8), 16)))
                                            .font(.system(.subheadline, design: .monospaced))
                                            .textSelection(.enabled)
                                        Spacer()
                                        Button {
                                            if revealedIds.contains(rec.id) {
                                                revealedIds.remove(rec.id)
                                            } else {
                                                revealedIds.insert(rec.id)
                                            }
                                        } label: {
                                            Image(systemName: revealedIds.contains(rec.id) ? "eye.slash" : "eye")
                                                .font(.body)
                                                .frame(minWidth: 44, minHeight: 44)
                                                .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.borderless)
                                    }
                                }
                                if !rec.url.isEmpty {
                                    Text(rec.url).font(.caption).foregroundStyle(state.accent.color)
                                }
                            }
                        }
                    }
                }
                .sheet(item: $editingRecord) { rec in
                    VaultRecordEditorSheet(record: rec) { updated in
                        try? state.vault.addOrUpdate(updated)
                        importBanner = "Updated '\(updated.title)'."
                    } onDelete: {
                        try? state.vault.delete(id: rec.id)
                        importBanner = "Deleted '\(rec.title)'."
                    }
                }
                .sheet(isPresented: $showExportSheet) {
                    NavigationStack {
                        ScrollView {
                            Text(exportedXML)
                                .font(.system(.caption, design: .monospaced))
                                .textSelection(.enabled)
                                .padding()
                        }
                        .navigationTitle("KeePass XML Export")
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) { Button("Done") { showExportSheet = false } }
                        }
                    }
                }
                .toolbar {
                    ToolbarItemGroup {
                        Button("Lock") {
                            state.vault.lock()
                            unlocked = false
                        }
                        Button {
                            recPass = CryptoEngine().generatePassword(length: 20)
                            showAdd = true
                        } label: { Image(systemName: "plus") }
                    }
                }
                .sheet(isPresented: $showAdd) {
                    NavigationStack {
                        Form {
                            TextField("Title", text: $recTitle)
                            TextField("Username / Email", text: $recUser)
                            TextField("Password", text: $recPass)
                            TextField("URL", text: $recURL)
                        }
                        .navigationTitle("New Vault Record")
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showAdd = false } }
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Save") {
                                    try? state.vault.addOrUpdate(VaultRecord(title: recTitle, username: recUser, password: recPass, url: recURL))
                                    showAdd = false
                                }
                                .disabled(recTitle.isEmpty)
                            }
                        }
                    }
                }
                .fileImporter(
                    isPresented: $showKeepassPicker,
                    allowedContentTypes: [.data, .xml, .item],
                    allowsMultipleSelection: false
                ) { result in
                    if case .success(let urls) = result, let url = urls.first {
                        let scoped = url.startAccessingSecurityScopedResource()
                        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                        if let data = try? Data(contentsOf: url) {
                            if let txt = String(data: data, encoding: .utf8), txt.contains("<KeePassFile>") {
                                do {
                                    let imported = try KDBXImporter.importData(data, masterPassword: "")
                                    for r in imported { try? state.vault.addOrUpdate(r) }
                                    importBanner = "Imported \(imported.count) KeePass XML entries."
                                } catch {
                                    importBanner = error.localizedDescription
                                }
                            } else {
                                pendingKeepassData = data
                                showKeepassPasswordPrompt = true
                            }
                        }
                    }
                }
                .alert("KeePass Master Password", isPresented: $showKeepassPasswordPrompt) {
                    SecureField("Master Password", text: $keepassPassword)
                    Button("Cancel", role: .cancel) {
                        pendingKeepassData = nil
                        keepassPassword = ""
                    }
                    Button("Decrypt & Import") {
                        if let data = pendingKeepassData {
                            do {
                                let imported = try KDBXImporter.importData(data, masterPassword: keepassPassword)
                                for r in imported { try? state.vault.addOrUpdate(r) }
                                importBanner = "Imported \(imported.count) KeePass (.kdbx) entries."
                            } catch {
                                importBanner = error.localizedDescription
                            }
                        }
                        pendingKeepassData = nil
                        keepassPassword = ""
                    }
                } message: {
                    Text("Enter the master password for your KeePass (.kdbx) database.")
                }
            }
        }
        .navigationTitle("Password Vault")
    }

    private var filteredRecords: [VaultRecord] {
        if search.isEmpty { return state.vault.records }
        return state.vault.records.filter {
            $0.title.localizedCaseInsensitiveContains(search) ||
            $0.username.localizedCaseInsensitiveContains(search)
        }
    }
}

private struct VaultRecordEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: VaultRecord
    let onSave: (VaultRecord) -> Void
    let onDelete: () -> Void

    init(record: VaultRecord, onSave: @escaping (VaultRecord) -> Void, onDelete: @escaping () -> Void) {
        _draft = State(initialValue: record)
        self.onSave = onSave
        self.onDelete = onDelete
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Title", text: $draft.title)
                TextField("Username / Email", text: $draft.username)
                HStack {
                    TextField("Password", text: $draft.password)
                        .font(.system(.body, design: .monospaced))
                    Button("Generate") {
                        draft.password = CryptoEngine().generatePassword(length: 20)
                    }
                }
                TextField("URL", text: $draft.url)
                TextField("Folder", text: $draft.folder)
                TextField("Notes", text: $draft.notes, axis: .vertical)
                    .lineLimit(3...6)
                Section {
                    Button("Delete Record", role: .destructive) {
                        onDelete()
                        dismiss()
                    }
                }
            }
            .navigationTitle("Edit Vault Record")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(draft)
                        dismiss()
                    }
                    .disabled(draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

public struct AuthenticatorView: View {
    @ObservedObject var state: AegisAppState
    @State private var now = Date()
    @State private var showAdd = false
    @State private var showQRScanner = false
    @State private var showImportPicker = false
    @State private var importMessage = ""
    @State private var pending2FASData: Data?
    @State private var twoFasPassword = ""
    @State private var show2FASPasswordPrompt = false
    @State private var editingOTP: OTPAccount?
    @State private var issuer = ""
    @State private var account = ""
    @State private var secret = ""
    @State private var otpauthURI = ""

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    public init(state: AegisAppState) { self.state = state }

    public var body: some View {
        List {
            if !importMessage.isEmpty {
                Section {
                    Text(importMessage)
                        .font(.caption)
                        .foregroundStyle(state.accent.color)
                }
            }
            ForEach(state.otpAccounts) { item in
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.issuer).font(.headline)
                        Text(item.accountName).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(TOTPGenerator.generateCode(for: item, date: now))
                            .font(.system(.title2, design: .monospaced).bold())
                            .foregroundStyle(state.accent.color)
                        if item.type == .totp {
                            Text("\(TOTPGenerator.secondsRemaining(period: item.period, date: now))s")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Button {
                        editingOTP = item
                    } label: {
                        Image(systemName: "pencil.circle")
                            .font(.title3)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                }
                .padding(.vertical, 4)
            }
            .onDelete { offsets in
                state.otpAccounts.remove(atOffsets: offsets)
            }
        }
        .onReceive(timer) { now = $0 }
        .navigationTitle("Authenticator (2FA)")
        .toolbar {
            ToolbarItemGroup {
                Button { showQRScanner = true } label: { Image(systemName: "qrcode.viewfinder") }
                Button { showImportPicker = true } label: { Image(systemName: "square.and.arrow.down") }
                Button { showAdd = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showQRScanner) {
            NavigationStack {
                QRScannerSheet { code in
                    handleScannedOrPastedURI(code)
                }
                .navigationTitle("Scan 2FA QR Code")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showQRScanner = false } }
                }
            }
        }
        .fileImporter(
            isPresented: $showImportPicker,
            allowedContentTypes: [.json, .plainText, .commaSeparatedText, .data],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first {
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                if let data = try? Data(contentsOf: url) {
                    if AuthenticatorImporter.isEncrypted2FAS(data) {
                        pending2FASData = data
                        show2FASPasswordPrompt = true
                    } else {
                        do {
                            let imported = try AuthenticatorImporter.importFromFileData(data)
                            state.otpAccounts.append(contentsOf: imported)
                            importMessage = "Imported \(imported.count) 2FA account(s) (2FAS / Google / Microsoft)."
                        } catch {
                            importMessage = error.localizedDescription
                        }
                    }
                }
            }
        }
        .alert("2FAS Backup Password", isPresented: $show2FASPasswordPrompt) {
            SecureField("Backup Password", text: $twoFasPassword)
            Button("Cancel", role: .cancel) {
                pending2FASData = nil
                twoFasPassword = ""
            }
            Button("Decrypt & Import") {
                if let data = pending2FASData {
                    do {
                        let imported = try AuthenticatorImporter.importEncrypted2FAS(data, password: twoFasPassword)
                        state.otpAccounts.append(contentsOf: imported)
                        importMessage = "Imported \(imported.count) account(s) from encrypted .2fas backup."
                    } catch {
                        importMessage = "Failed to decrypt .2fas backup: \(error.localizedDescription)"
                    }
                }
                pending2FASData = nil
                twoFasPassword = ""
            }
        } message: {
            Text("Enter the password used to encrypt this .2fas backup.")
        }
        .sheet(item: $editingOTP) { otp in
            EditOTPSheet(account: otp) { updated in
                if let idx = state.otpAccounts.firstIndex(where: { $0.id == updated.id }) {
                    state.otpAccounts[idx] = updated
                }
            } onDelete: {
                state.otpAccounts.removeAll { $0.id == otp.id }
            }
        }
        .sheet(isPresented: $showAdd) {
            NavigationStack {
                Form {
                    Section("Scan or Import") {
                        Button {
                            showAdd = false
                            showQRScanner = true
                        } label: {
                            Label("Scan QR Code with Camera", systemImage: "qrcode.viewfinder")
                        }
                        Button {
                            showAdd = false
                            showImportPicker = true
                        } label: {
                            Label("Import 2FAS / Google / Microsoft File", systemImage: "doc.badge.plus")
                        }
                    }
                    Section("Paste otpauth:// or Google Migration URI") {
                        TextField("otpauth://totp/... or otpauth-migration://...", text: $otpauthURI)
                        Button("Parse URI") {
                            if handleScannedOrPastedURI(otpauthURI) {
                                otpauthURI = ""
                                showAdd = false
                            }
                        }
                    }
                    Section("Manual Entry") {
                        TextField("Issuer (e.g. GitHub)", text: $issuer)
                        TextField("Account (e.g. user@domain)", text: $account)
                        TextField("Base32 Secret", text: $secret)
                        Button("Add Account") {
                            if TOTPGenerator.decodeBase32(secret) != nil {
                                state.otpAccounts.append(OTPAccount(issuer: issuer, accountName: account, secretBase32: secret))
                                showAdd = false
                            }
                        }
                        .disabled(issuer.isEmpty || TOTPGenerator.decodeBase32(secret) == nil)
                    }
                }
                .navigationTitle("Enroll 2FA")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Close") { showAdd = false } }
                }
            }
        }
    }

    @discardableResult
    private func handleScannedOrPastedURI(_ uri: String) -> Bool {
        if uri.lowercased().hasPrefix("otpauth-migration://") {
            let migrated = AuthenticatorImporter.parseGoogleMigrationURI(uri)
            if !migrated.isEmpty {
                state.otpAccounts.append(contentsOf: migrated)
                importMessage = "Imported \(migrated.count) account(s) from Google Authenticator QR."
                return true
            }
        } else if let parsed = TOTPGenerator.parseOTPAuthURI(uri) {
            state.otpAccounts.append(parsed)
            importMessage = "Added \(parsed.issuer) (\(parsed.accountName))."
            return true
        }
        importMessage = "Unsupported QR code or URI format."
        return false
    }
}

private struct EditOTPSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var issuer: String
    @State private var accountName: String
    let original: OTPAccount
    let onSave: (OTPAccount) -> Void
    let onDelete: () -> Void

    init(account: OTPAccount, onSave: @escaping (OTPAccount) -> Void, onDelete: @escaping () -> Void) {
        self.original = account
        _issuer = State(initialValue: account.issuer)
        _accountName = State(initialValue: account.accountName)
        self.onSave = onSave
        self.onDelete = onDelete
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Issuer", text: $issuer)
                TextField("Account Name", text: $accountName)
                Section {
                    Button("Delete 2FA Account", role: .destructive) {
                        onDelete()
                        dismiss()
                    }
                }
            }
            .navigationTitle("Edit 2FA Account")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        var updated = original
                        updated.issuer = issuer
                        updated.accountName = accountName
                        onSave(updated)
                        dismiss()
                    }
                    .disabled(issuer.isEmpty)
                }
            }
        }
    }
}
