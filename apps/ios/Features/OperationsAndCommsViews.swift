import SwiftUI
import AegisCore
import AegisHardware

public struct ProjectManagementView: View {
    @ObservedObject var state: AegisAppState
    @State private var selectedColumn: TaskColumn = .backlog
    @State private var showAdd = false
    @State private var projectName = "Aegis Core"
    @State private var title = ""
    @State private var details = ""
    @State private var priority: TaskPriority = .medium
    @State private var editingTask: ProjectTask?

    public init(state: AegisAppState) { self.state = state }

    public var body: some View {
        VStack(spacing: 0) {
            Picker("Column", selection: $selectedColumn) {
                ForEach(TaskColumn.allCases, id: \.self) { col in
                    Text("\(col.rawValue) (\(state.tasks.filter { $0.column == col }.count))").tag(col)
                }
            }
            .pickerStyle(.segmented)
            .padding()

            List {
                ForEach(state.tasks.filter { $0.column == selectedColumn }) { task in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(task.projectName).font(.caption2.bold()).foregroundStyle(state.accent.color)
                            Spacer()
                            Text(task.priority.rawValue).font(.caption2).padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Color.secondary.opacity(0.15), in: Capsule())
                            Button {
                                editingTask = task
                            } label: {
                                Image(systemName: "pencil.circle")
                                    .font(.title3)
                                    .frame(minWidth: 44, minHeight: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.borderless)
                        }
                        Text(task.title).font(.headline)
                        if !task.details.isEmpty {
                            Text(task.details).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .swipeActions(edge: .trailing) {
                        Button("Delete", role: .destructive) {
                            state.deleteEntity(id: task.id, entityType: "ProjectTask")
                        }
                        if let nextIdx = TaskColumn.allCases.firstIndex(of: task.column).map({ $0 + 1 }),
                           nextIdx < TaskColumn.allCases.count {
                            Button("Advance") {
                                var updated = task
                                updated.column = TaskColumn.allCases[nextIdx]
                                updated.version += 1
                                updated.updatedAt = Date()
                                state.addTask(updated)
                            }
                            .tint(.green)
                        }
                    }
                }
            }
        }
        .navigationTitle("Project Management")
        .toolbar {
            Button { showAdd = true } label: { Image(systemName: "plus") }
        }
        .sheet(isPresented: $showAdd) {
            NavigationStack {
                Form {
                    TextField("Project Name", text: $projectName)
                    TextField("Task Title", text: $title)
                    TextField("Details", text: $details)
                    Picker("Priority", selection: $priority) {
                        ForEach(TaskPriority.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                }
                .navigationTitle("New Task")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showAdd = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            state.addTask(ProjectTask(projectName: projectName, title: title, details: details, column: selectedColumn, priority: priority))
                            title = ""
                            details = ""
                            showAdd = false
                        }
                        .disabled(title.isEmpty)
                    }
                }
            }
        }
        .sheet(item: $editingTask) { task in
            EditTaskSheet(task: task) { updated in
                state.addTask(updated)
            } onDelete: {
                state.deleteEntity(id: task.id, entityType: "ProjectTask")
            }
        }
    }
}

private struct EditTaskSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: ProjectTask
    let onSave: (ProjectTask) -> Void
    let onDelete: () -> Void

    init(task: ProjectTask, onSave: @escaping (ProjectTask) -> Void, onDelete: @escaping () -> Void) {
        _draft = State(initialValue: task)
        self.onSave = onSave
        self.onDelete = onDelete
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Project Name", text: $draft.projectName)
                TextField("Title", text: $draft.title)
                TextField("Details", text: $draft.details, axis: .vertical).lineLimit(2...5)
                Picker("Column", selection: $draft.column) {
                    ForEach(TaskColumn.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                Picker("Priority", selection: $draft.priority) {
                    ForEach(TaskPriority.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                Section {
                    Button("Delete Task", role: .destructive) {
                        onDelete()
                        dismiss()
                    }
                }
            }
            .navigationTitle("Edit Task")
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

public struct ITOperationsAndRacklineView: View {
    @ObservedObject var state: AegisAppState
    @State private var tab = 0
    @State private var showAddAsset = false
    @State private var editingAsset: InfrastructureAsset?
    @State private var showAddTicket = false
    @State private var editingTicket: HelpdeskTicket?

    @State private var newTag = "AST-004"
    @State private var newName = ""
    @State private var newCat = "Server"
    @State private var newRack = "Rack-A1"
    @State private var newUnit = 30
    @State private var newHeight = 1
    @State private var newIP = ""

    @State private var ticketNum = "INC-101"
    @State private var ticketSubj = ""
    @State private var ticketDesc = ""
    @State private var ticketPrio: TaskPriority = .medium

    public init(state: AegisAppState) { self.state = state }

    public var body: some View {
        VStack(spacing: 0) {
            Picker("View", selection: $tab) {
                Text("Rackline Elevation").tag(0)
                Text("Assets (\(state.assets.count))").tag(1)
                Text("Helpdesk (\(state.tickets.count))").tag(2)
            }
            .pickerStyle(.segmented)
            .padding()

            if tab == 0 {
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Rack-A1 (42U Standard)")
                            .font(.headline)
                        ForEach((1...42).reversed(), id: \.self) { unit in
                            let asset = state.assets.first {
                                let start = $0.rackUnitStart ?? 0
                                let h = $0.rackUnitHeight ?? 1
                                return unit >= start && unit < start + h
                            }
                            HStack {
                                Text(String(format: "U%02d", unit))
                                    .font(.system(.caption, design: .monospaced))
                                    .frame(width: 34, alignment: .leading)
                                if let asset {
                                    HStack {
                                        Text("\(asset.name) (\(asset.category))")
                                            .font(.caption.bold())
                                        Spacer()
                                        Text(asset.ipAddress ?? "")
                                            .font(.system(.caption2, design: .monospaced))
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5)
                                    .background(state.accent.color.opacity(0.22), in: RoundedRectangle(cornerRadius: 6))
                                } else {
                                    RoundedRectangle(cornerRadius: 4)
                                        .fill(Color.secondary.opacity(0.08))
                                        .frame(height: 22)
                                }
                            }
                        }
                    }
                    .padding()
                }
            } else if tab == 1 {
                List {
                    ForEach(state.assets) { a in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(a.assetTag).font(.caption.bold()).foregroundStyle(state.accent.color)
                                Text(a.name).font(.headline)
                                Spacer()
                                Button {
                                    editingAsset = a
                                } label: {
                                    Image(systemName: "pencil.circle")
                                        .font(.title3)
                                        .frame(minWidth: 44, minHeight: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.borderless)
                            }
                            Text("\(a.category) • \(a.status) • Rack: \(a.rackName ?? "N/A") • IP: \(a.ipAddress ?? "N/A")")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .onDelete { offsets in
                        for idx in offsets {
                            state.deleteEntity(id: state.assets[idx].id, entityType: "InfrastructureAsset")
                        }
                    }
                }
            } else {
                List {
                    ForEach(state.tickets) { t in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(t.ticketNumber).font(.caption.bold()).foregroundStyle(state.accent.color)
                                Text(t.subject).font(.headline)
                                Spacer()
                                Button {
                                    editingTicket = t
                                } label: {
                                    Image(systemName: "pencil.circle")
                                        .font(.title3)
                                        .frame(minWidth: 44, minHeight: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.borderless)
                            }
                            Text("\(t.status) • \(t.priority.rawValue) • \(t.description)")
                                .font(.caption).foregroundStyle(.secondary).lineLimit(2)
                        }
                    }
                    .onDelete { offsets in
                        for idx in offsets {
                            state.deleteEntity(id: state.tickets[idx].id, entityType: "HelpdeskTicket")
                        }
                    }
                }
            }
        }
        .navigationTitle("IT Operations & Rackline")
        .toolbar {
            Button {
                if tab == 2 {
                    showAddTicket = true
                } else {
                    showAddAsset = true
                }
            } label: {
                Image(systemName: "plus")
            }
        }
        .sheet(isPresented: $showAddAsset) {
            NavigationStack {
                Form {
                    TextField("Asset Tag", text: $newTag)
                    TextField("Device Name", text: $newName)
                    TextField("Category (Server, Switch, Firewall)", text: $newCat)
                    TextField("Rack Name", text: $newRack)
                    Stepper("Rack Unit U\(newUnit)", value: $newUnit, in: 1...42)
                    Stepper("Height \(newHeight)U", value: $newHeight, in: 1...8)
                    TextField("IP Address", text: $newIP)
                }
                .navigationTitle("New Asset")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showAddAsset = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            state.addAsset(InfrastructureAsset(
                                assetTag: newTag, name: newName, category: newCat,
                                rackName: newRack, rackUnitStart: newUnit, rackUnitHeight: newHeight,
                                ipAddress: newIP.isEmpty ? nil : newIP
                            ))
                            newName = ""; newIP = ""
                            showAddAsset = false
                        }
                        .disabled(newName.isEmpty)
                    }
                }
            }
        }
        .sheet(item: $editingAsset) { asset in
            EditAssetSheet(asset: asset) { updated in
                state.addAsset(updated)
            } onDelete: {
                state.deleteEntity(id: asset.id, entityType: "InfrastructureAsset")
            }
        }
        .sheet(isPresented: $showAddTicket) {
            NavigationStack {
                Form {
                    TextField("Ticket #", text: $ticketNum)
                    TextField("Subject", text: $ticketSubj)
                    TextField("Description", text: $ticketDesc, axis: .vertical).lineLimit(2...4)
                    Picker("Priority", selection: $ticketPrio) {
                        ForEach(TaskPriority.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                }
                .navigationTitle("New Helpdesk Ticket")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showAddTicket = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            state.addTicket(HelpdeskTicket(ticketNumber: ticketNum, subject: ticketSubj, description: ticketDesc, priority: ticketPrio))
                            ticketSubj = ""; ticketDesc = ""
                            showAddTicket = false
                        }
                        .disabled(ticketSubj.isEmpty)
                    }
                }
            }
        }
        .sheet(item: $editingTicket) { ticket in
            EditTicketSheet(ticket: ticket) { updated in
                state.addTicket(updated)
            } onDelete: {
                state.deleteEntity(id: ticket.id, entityType: "HelpdeskTicket")
            }
        }
    }
}

private struct EditAssetSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: InfrastructureAsset
    @State private var ipText: String
    let onSave: (InfrastructureAsset) -> Void
    let onDelete: () -> Void

    init(asset: InfrastructureAsset, onSave: @escaping (InfrastructureAsset) -> Void, onDelete: @escaping () -> Void) {
        _draft = State(initialValue: asset)
        _ipText = State(initialValue: asset.ipAddress ?? "")
        self.onSave = onSave
        self.onDelete = onDelete
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Asset Tag", text: $draft.assetTag)
                TextField("Name", text: $draft.name)
                TextField("Category", text: $draft.category)
                TextField("IP Address", text: $ipText)
                TextField("Status (Online/Maintenance)", text: $draft.status)
                Section {
                    Button("Delete Asset", role: .destructive) {
                        onDelete()
                        dismiss()
                    }
                }
            }
            .navigationTitle("Edit Asset")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        draft.ipAddress = ipText.isEmpty ? nil : ipText
                        draft.version += 1
                        draft.updatedAt = Date()
                        onSave(draft)
                        dismiss()
                    }
                    .disabled(draft.name.isEmpty)
                }
            }
        }
    }
}

private struct EditTicketSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: HelpdeskTicket
    let onSave: (HelpdeskTicket) -> Void
    let onDelete: () -> Void

    init(ticket: HelpdeskTicket, onSave: @escaping (HelpdeskTicket) -> Void, onDelete: @escaping () -> Void) {
        _draft = State(initialValue: ticket)
        self.onSave = onSave
        self.onDelete = onDelete
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Subject", text: $draft.subject)
                TextField("Status (Open/In Progress/Resolved)", text: $draft.status)
                Picker("Priority", selection: $draft.priority) {
                    ForEach(TaskPriority.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                TextField("Description", text: $draft.description, axis: .vertical).lineLimit(2...5)
                Section {
                    Button("Delete Ticket", role: .destructive) {
                        onDelete()
                        dismiss()
                    }
                }
            }
            .navigationTitle("Edit Ticket")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        draft.version += 1
                        draft.updatedAt = Date()
                        onSave(draft)
                        dismiss()
                    }
                    .disabled(draft.subject.isEmpty)
                }
            }
        }
    }
}

public struct CommunicationAndBitChatView: View {
    @ObservedObject var state: AegisAppState
    @State private var draft = ""

    public init(state: AegisAppState) { self.state = state }

    public var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(state.bitChat.isScanning ? "Stop BLE Scan" : "Scan BitChat Peers") {
                    if state.bitChat.isScanning {
                        state.bitChat.stopScanning()
                    } else {
                        state.bitChat.startScanning()
                    }
                }
                .buttonStyle(.borderedProminent)
                Spacer()
                Text("BLE: \(state.bitChat.bluetoothState)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding()

            List {
                Section("Discovered BLE Peers (\(state.bitChat.discoveredPeers.count))") {
                    if state.bitChat.discoveredPeers.isEmpty {
                        Text("No BLE peers discovered yet. Messages are queued locally (store-and-forward).")
                            .font(.caption).foregroundStyle(.secondary)
                    } else {
                        ForEach(state.bitChat.discoveredPeers) { peer in
                            HStack {
                                Image(systemName: peer.isBitChatCompatible ? "checkmark.seal.fill" : "dot.radiowaves.left.and.right")
                                    .foregroundStyle(peer.isBitChatCompatible ? .green : .secondary)
                                Text(peer.name)
                                Spacer()
                                Text("\(peer.rssi) dBm").font(.caption.monospaced())
                            }
                        }
                    }
                }

                Section("BitChat Mesh Messages (\(state.bitChat.messages.count))") {
                    ForEach(state.bitChat.messages) { msg in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text(msg.senderName).font(.caption.bold())
                                Spacer()
                                Text(msg.isEncrypted ? "ChaCha20 Encrypted" : "Plain")
                                    .font(.caption2).foregroundStyle(.green)
                            }
                            Text(msg.body).font(.body)
                        }
                    }
                }
            }

            HStack {
                TextField("Send encrypted offline mesh message...", text: $draft)
                    .textFieldStyle(.roundedBorder)
                Button("Send") {
                    guard !draft.isEmpty else { return }
                    state.bitChat.sendLocalMeshMessage(text: draft)
                    draft = ""
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
        }
        .navigationTitle("Comms & BitChat")
    }
}

public struct HardwareLabView: View {
    @ObservedObject var state: AegisAppState
    @State private var writeText = "https://aegis.local"

    public init(state: AegisAppState) { self.state = state }

    public var body: some View {
        List {
            Section("NFC Lab (Core NFC)") {
                Text(state.nfcLab.statusMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Read NDEF Tag") {
                    state.nfcLab.startReadSession()
                }
                HStack {
                    TextField("NDEF Text / URI", text: $writeText)
                    Button("Write") {
                        state.nfcLab.startWriteTextSession(text: writeText)
                    }
                }
                ForEach(state.nfcLab.scannedRecords) { rec in
                    VStack(alignment: .leading) {
                        Text("Type: \(rec.type) (\(rec.byteCount) bytes)").font(.caption.bold())
                        Text(rec.payloadText).font(.body)
                    }
                }
            }

            Section("Platform Compatibility Matrix") {
                LabeledContent("NDEF Read/Write", value: state.nfcLab.isSupported ? "Supported" : "Physical iPhone Required")
                LabeledContent("Arbitrary UID / Payment Cloning", value: "Blocked by iOS CoreNFC")
                LabeledContent("BLE GATT Scanner", value: "Supported (CoreBluetooth)")
            }
        }
        .navigationTitle("Hardware Lab")
    }
}
