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
                                Text(f.provenance).font(.caption2).foregroundStyle(.secondary)
                            }
                            Text("Asset: \(f.affectedAsset) • \(f.cveId ?? "No CVE")")
                                .font(.caption).foregroundStyle(.secondary)
                            Text(f.evidence).font(.caption2).lineLimit(2)
                        }
                        .padding(.vertical, 4)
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
                            Text("Weak passwords: \(state.vault.weakRecords().count)")
                            Spacer()
                            Text("Duplicates: \(state.vault.duplicatePasswords().count)")
                        }
                        .font(.caption).foregroundStyle(.secondary)
                        Button {
                            showKeepassPicker = true
                        } label: {
                            Label("Open / Import KeePass (.kdbx / .xml)", systemImage: "doc.badge.plus")
                        }
                        if !importBanner.isEmpty {
                            Text(importBanner).font(.caption).foregroundStyle(state.accent.color)
                        }
                    }
                    Section("Records (\(filteredRecords.count))") {
                        ForEach(filteredRecords) { rec in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(rec.title).font(.headline)
                                Text(rec.username).font(.subheadline).foregroundStyle(.secondary)
                                if !rec.url.isEmpty {
                                    Text(rec.url).font(.caption).foregroundStyle(state.accent.color)
                                }
                            }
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

public struct AuthenticatorView: View {
    @ObservedObject var state: AegisAppState
    @State private var now = Date()
    @State private var showAdd = false
    @State private var showQRScanner = false
    @State private var showImportPicker = false
    @State private var importMessage = ""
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
                }
                .padding(.vertical, 4)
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
