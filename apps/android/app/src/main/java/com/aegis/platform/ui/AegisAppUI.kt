package com.aegis.platform.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.foundation.Image
import androidx.compose.ui.draw.clip
import com.aegis.platform.R
import com.aegis.platform.core.*
import com.aegis.platform.database.LocalDatabase
import com.aegis.platform.hardware.AndroidHardwareLabManager
import com.aegis.platform.networking.*
import com.aegis.platform.security.*
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.io.File
import java.util.UUID

enum class AndroidNavModule(val title: String, val icon: ImageVector) {
    DASHBOARD("Dashboard", Icons.Default.Dashboard),
    CYBERSECURITY("Cybersecurity", Icons.Default.Security),
    VAULT("Password Vault", Icons.Default.Key),
    AUTHENTICATOR("Authenticator", Icons.Default.LockClock),
    PROJECTS("Projects", Icons.Default.Checklist),
    RACKLINE("IT & Rackline", Icons.Default.Dns),
    BITCHAT("Comms & BitChat", Icons.Default.Forum),
    IT_TOOLS("IT-Tools", Icons.Default.Build),
    API_STUDIO("API Studio", Icons.Default.Http),
    DIAGRAMS("Diagram Studio", Icons.Default.AccountTree),
    KNOWLEDGE("Knowledge", Icons.Default.Book),
    HARDWARE("Hardware Lab", Icons.Default.Nfc),
    SETTINGS("Admin & Settings", Icons.Default.Settings)
}

@Composable
fun AegisLogo(sizeDp: Int = 40) {
    Image(
        painter = painterResource(id = R.drawable.ic_aegis_logo),
        contentDescription = "Aegis SecOps Logo",
        modifier = Modifier
            .size(sizeDp.dp)
            .clip(RoundedCornerShape((sizeDp / 4).dp))
    )
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AegisPlatformApp(
    db: LocalDatabase,
    vaultFile: File,
    hardwareLab: AndroidHardwareLabManager,
    serverManager: ServerManager
) {
    var selectedModule by remember { mutableStateOf(AndroidNavModule.DASHBOARD) }
    var language by remember { mutableStateOf(AppLanguage.ENGLISH) }
    var accent by remember { mutableStateOf(AccentPreset.CYBER_CYAN) }
    var darkTheme by remember { mutableStateOf(true) }
    var servers by remember { mutableStateOf(serverManager.loadServers()) }
    var selectedServerId by remember { mutableStateOf(servers.firstOrNull()?.id) }
    var backendStatus by remember { mutableStateOf("Disconnected (Offline-First)") }
    var showAddServerDialog by remember { mutableStateOf(false) }
    var editingServer by remember { mutableStateOf<DockerServerEntry?>(null) }
    val deviceId = remember { serverManager.getOrCreateDeviceId() }

    var tasks by remember { mutableStateOf(db.fetchTasks()) }
    var findings by remember { mutableStateOf(db.fetchFindings()) }
    var assets by remember { mutableStateOf(db.fetchAssets()) }
    var otpAccounts by remember {
        mutableStateOf(listOf(OtpAccount(issuer = "Aegis Local Demo", accountName = "admin@aegis.local", secretBase32 = "JBSWY3DPEHPK3PXP")))
    }

    LaunchedEffect(Unit) {
        if (tasks.isEmpty()) {
            db.upsertTask(ProjectTask(projectName = "Aegis Core", title = "Verify TLS pinning on gateway", column = TaskColumn.InProgress, priority = TaskPriority.High))
            tasks = db.fetchTasks()
        }
        if (assets.isEmpty()) {
            db.upsertAsset(InfrastructureAsset(assetTag = "AST-001", name = "Edge Firewall FW-01", category = "Firewall", rackName = "Rack-A1", rackUnitStart = 42, rackUnitHeight = 1, ipAddress = "10.0.0.1"))
            db.upsertAsset(InfrastructureAsset(assetTag = "AST-002", name = "Proxmox PVE-01", category = "Server", rackName = "Rack-A1", rackUnitStart = 38, rackUnitHeight = 2, ipAddress = "10.0.10.10"))
            assets = db.fetchAssets()
        }
    }

    val drawerState = rememberDrawerState(DrawerValue.Closed)
    val scope = rememberCoroutineScope()
    val accentColor = Color(accent.argb)
    val colors = if (darkTheme) {
        darkColorScheme(primary = accentColor, secondary = accentColor)
    } else {
        lightColorScheme(primary = accentColor, secondary = accentColor)
    }

    val layoutDir = if (language.isRtl) LayoutDirection.Rtl else LayoutDirection.Ltr

    CompositionLocalProvider(LocalLayoutDirection provides layoutDir) {
        MaterialTheme(colorScheme = colors) {
            ModalNavigationDrawer(
                drawerState = drawerState,
                drawerContent = {
                    ModalDrawerSheet {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(12.dp),
                            modifier = Modifier.padding(16.dp)
                        ) {
                            AegisLogo(40)
                            Column {
                                Text("Aegis SecOps", style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
                                Text("Unified Platform", style = MaterialTheme.typography.labelSmall)
                            }
                        }
                        HorizontalDivider()
                        LazyColumn {
                            items(AndroidNavModule.entries) { mod ->
                                NavigationDrawerItem(
                                    label = { Text(mod.title) },
                                    icon = { Icon(mod.icon, contentDescription = mod.title) },
                                    selected = selectedModule == mod,
                                    onClick = {
                                        selectedModule = mod
                                        scope.launch { drawerState.close() }
                                    },
                                    modifier = Modifier.padding(NavigationDrawerItemDefaults.ItemPadding)
                                )
                            }
                        }
                    }
                }
            ) {
                Scaffold(
                    topBar = {
                        TopAppBar(
                            title = { Text(selectedModule.title) },
                            navigationIcon = {
                                IconButton(onClick = { scope.launch { drawerState.open() } }) {
                                    Icon(Icons.Default.Menu, contentDescription = "Menu")
                                }
                            }
                        )
                    },
                    bottomBar = {
                        NavigationBar {
                            listOf(
                                AndroidNavModule.DASHBOARD,
                                AndroidNavModule.CYBERSECURITY,
                                AndroidNavModule.VAULT,
                                AndroidNavModule.PROJECTS,
                                AndroidNavModule.IT_TOOLS
                            ).forEach { mod ->
                                NavigationBarItem(
                                    selected = selectedModule == mod,
                                    onClick = { selectedModule = mod },
                                    icon = { Icon(mod.icon, contentDescription = mod.title) },
                                    label = { Text(mod.title.split(" ").first()) }
                                )
                            }
                        }
                    }
                ) { padding ->
                    Box(modifier = Modifier.padding(padding).fillMaxSize()) {
                        when (selectedModule) {
                            AndroidNavModule.DASHBOARD -> DashboardScreen(
                                db = db,
                                backendStatus = backendStatus,
                                activeServer = servers.firstOrNull { it.id == selectedServerId },
                                findingsCount = findings.size,
                                tasksCount = tasks.size,
                                assetsCount = assets.size,
                                onAddServer = { showAddServerDialog = true },
                                onNavigate = { selectedModule = it }
                            )
                            AndroidNavModule.CYBERSECURITY -> CybersecurityScreen(
                                findings = findings,
                                onSave = { f ->
                                    db.upsertFinding(f)
                                    findings = db.fetchFindings()
                                },
                                onDelete = { id ->
                                    db.deleteEntity(id, "SecurityFinding")
                                    findings = db.fetchFindings()
                                }
                            )
                            AndroidNavModule.VAULT -> VaultScreen(IsolatedVaultStore(vaultFile))
                            AndroidNavModule.AUTHENTICATOR -> AuthenticatorScreen(
                                accounts = otpAccounts,
                                onAdd = { acc -> otpAccounts = otpAccounts + acc },
                                onUpdate = { updated -> otpAccounts = otpAccounts.map { if (it.id == updated.id) updated else it } },
                                onDelete = { id -> otpAccounts = otpAccounts.filterNot { it.id == id } }
                            )
                            AndroidNavModule.PROJECTS -> ProjectsScreen(
                                tasks = tasks,
                                onSave = { t ->
                                    db.upsertTask(t)
                                    tasks = db.fetchTasks()
                                },
                                onDelete = { id ->
                                    db.deleteEntity(id, "ProjectTask")
                                    tasks = db.fetchTasks()
                                }
                            )
                            AndroidNavModule.RACKLINE -> RacklineScreen(
                                assets = assets,
                                onSave = { a ->
                                    db.upsertAsset(a)
                                    assets = db.fetchAssets()
                                },
                                onDelete = { id ->
                                    db.deleteEntity(id, "InfrastructureAsset")
                                    assets = db.fetchAssets()
                                }
                            )
                            AndroidNavModule.BITCHAT -> BitChatScreen(hardwareLab)
                            AndroidNavModule.IT_TOOLS -> ItToolsScreen()
                            AndroidNavModule.API_STUDIO -> ApiStudioScreen()
                            AndroidNavModule.DIAGRAMS -> DiagramStudioScreen(accentColor)
                            AndroidNavModule.KNOWLEDGE -> KnowledgeScreen()
                            AndroidNavModule.HARDWARE -> HardwareLabScreen(hardwareLab)
                            AndroidNavModule.SETTINGS -> SettingsScreen(
                                language = language,
                                onLanguageChange = { language = it },
                                darkTheme = darkTheme,
                                onThemeChange = { darkTheme = it },
                                accent = accent,
                                onAccentChange = { accent = it },
                                servers = servers,
                                selectedServerId = selectedServerId,
                                onSelectServer = { id ->
                                    selectedServerId = id
                                    val srv = servers.firstOrNull { it.id == id }
                                    if (srv != null) {
                                        scope.launch {
                                            serverManager.checkHealth(srv).onSuccess { (ver, profs) ->
                                                servers = servers.map {
                                                    if (it.id == id) it.copy(backendVersion = ver, enabledProfiles = profs) else it
                                                }
                                                serverManager.saveServers(servers)
                                                backendStatus = "Connected (v$ver)"
                                            }.onFailure {
                                                backendStatus = "Error: ${it.message}"
                                            }
                                        }
                                    }
                                },
                                onAddServer = { showAddServerDialog = true },
                                onEditServer = { editingServer = it },
                                onDeleteServer = { id ->
                                    servers = servers.filterNot { it.id == id }
                                    serverManager.saveServers(servers)
                                    if (selectedServerId == id) {
                                        selectedServerId = servers.firstOrNull()?.id
                                        if (servers.isEmpty()) backendStatus = "Disconnected (Offline-First)"
                                    }
                                },
                                onPairActive = {
                                    val srv = servers.firstOrNull { it.id == selectedServerId }
                                    if (srv != null) {
                                        scope.launch {
                                            serverManager.pairDevice(srv, deviceId).onSuccess {
                                                servers = servers.map { if (it.id == srv.id) it.copy(isPaired = true) else it }
                                                serverManager.saveServers(servers)
                                                backendStatus = "Paired & Connected"
                                            }.onFailure {
                                                backendStatus = "Pair failed: ${it.message}"
                                            }
                                        }
                                    }
                                },
                                onSyncNow = {
                                    val srv = servers.firstOrNull { it.id == selectedServerId }
                                    if (srv != null) {
                                        scope.launch {
                                            serverManager.syncAll(srv, db).onSuccess { pulled ->
                                                tasks = db.fetchTasks()
                                                findings = db.fetchFindings()
                                                assets = db.fetchAssets()
                                                backendStatus = "Synced ($pulled items from server)"
                                            }.onFailure {
                                                backendStatus = "Sync failed: ${it.message}"
                                            }
                                        }
                                    }
                                },
                                backendStatus = backendStatus
                            )
                        }
                    }
                }
            }

            if (showAddServerDialog) {
                var srvName by remember { mutableStateOf("") }
                var srvUrl by remember { mutableStateOf("") }
                var srvToken by remember { mutableStateOf("") }
                AlertDialog(
                    onDismissRequest = { showAddServerDialog = false },
                    title = { Text("Add Docker Server") },
                    text = {
                        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            OutlinedTextField(value = srvName, onValueChange = { srvName = it }, label = { Text("Server Name (e.g. Proxmox Lab)") })
                            OutlinedTextField(value = srvUrl, onValueChange = { srvUrl = it }, label = { Text("Server URL (https://host:8443)") })
                            OutlinedTextField(value = srvToken, onValueChange = { srvToken = it }, label = { Text("Pairing Token") })
                        }
                    },
                    confirmButton = {
                        Button(
                            onClick = {
                                val normalized = serverManager.normalizeUrl(srvUrl)
                                if (normalized.isNotEmpty()) {
                                    val entry = DockerServerEntry(
                                        name = srvName.ifBlank { "Docker Server" },
                                        serverUrl = normalized,
                                        pairingToken = srvToken
                                    )
                                    servers = servers + entry
                                    serverManager.saveServers(servers)
                                    selectedServerId = entry.id
                                    showAddServerDialog = false
                                    scope.launch {
                                        serverManager.checkHealth(entry).onSuccess { (ver, profs) ->
                                            var updated = entry.copy(backendVersion = ver, enabledProfiles = profs)
                                            if (entry.pairingToken.isNotBlank()) {
                                                serverManager.pairDevice(entry, deviceId).onSuccess {
                                                    updated = updated.copy(isPaired = true)
                                                }
                                            }
                                            servers = servers.map { if (it.id == entry.id) updated else it }
                                            serverManager.saveServers(servers)
                                            backendStatus = if (updated.isPaired) "Paired & Connected (v$ver)" else "Connected (v$ver)"
                                        }.onFailure {
                                            backendStatus = "Saved (Unreachable: ${it.message})"
                                        }
                                    }
                                }
                            },
                            enabled = srvUrl.isNotBlank()
                        ) { Text("Save & Test") }
                    },
                    dismissButton = {
                        TextButton(onClick = { showAddServerDialog = false }) { Text("Cancel") }
                    }
                )
            }

            editingServer?.let { srv ->
                var editName by remember(srv.id) { mutableStateOf(srv.name) }
                var editUrl by remember(srv.id) { mutableStateOf(srv.serverUrl) }
                var editToken by remember(srv.id) { mutableStateOf(srv.pairingToken) }
                AlertDialog(
                    onDismissRequest = { editingServer = null },
                    title = { Text("Edit Docker Server") },
                    text = {
                        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            OutlinedTextField(value = editName, onValueChange = { editName = it }, label = { Text("Server Name") })
                            OutlinedTextField(value = editUrl, onValueChange = { editUrl = it }, label = { Text("Server URL (https://host:8443)") })
                            OutlinedTextField(value = editToken, onValueChange = { editToken = it }, label = { Text("Pairing Token") })
                        }
                    },
                    confirmButton = {
                        Button(
                            onClick = {
                                val normalized = serverManager.normalizeUrl(editUrl)
                                if (normalized.isNotEmpty()) {
                                    val updated = srv.copy(
                                        name = editName.ifBlank { "Docker Server" },
                                        serverUrl = normalized,
                                        pairingToken = editToken,
                                        isPaired = if (srv.serverUrl != normalized) false else srv.isPaired
                                    )
                                    servers = servers.map { if (it.id == srv.id) updated else it }
                                    serverManager.saveServers(servers)
                                    selectedServerId = updated.id
                                    editingServer = null
                                    scope.launch {
                                        serverManager.checkHealth(updated).onSuccess { (ver, profs) ->
                                            var finalEntry = updated.copy(backendVersion = ver, enabledProfiles = profs)
                                            if (!finalEntry.isPaired && finalEntry.pairingToken.isNotBlank()) {
                                                serverManager.pairDevice(finalEntry, deviceId).onSuccess {
                                                    finalEntry = finalEntry.copy(isPaired = true)
                                                }
                                            }
                                            servers = servers.map { if (it.id == srv.id) finalEntry else it }
                                            serverManager.saveServers(servers)
                                            backendStatus = if (finalEntry.isPaired) "Paired & Connected (v$ver)" else "Connected (v$ver)"
                                        }.onFailure {
                                            backendStatus = "Updated (Unreachable: ${it.message})"
                                        }
                                    }
                                }
                            },
                            enabled = editUrl.isNotBlank()
                        ) { Text("Save & Test") }
                    },
                    dismissButton = {
                        TextButton(onClick = { editingServer = null }) { Text("Cancel") }
                    }
                )
            }
        }
    }
}

@Composable
private fun DashboardScreen(
    db: LocalDatabase,
    backendStatus: String,
    activeServer: DockerServerEntry?,
    findingsCount: Int,
    tasksCount: Int,
    assetsCount: Int,
    onAddServer: () -> Unit,
    onNavigate: (AndroidNavModule) -> Unit
) {
    var query by remember { mutableStateOf("") }
    val results = remember(query) { db.search(query) }

    LazyColumn(contentPadding = PaddingValues(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        item {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp), modifier = Modifier.fillMaxWidth()) {
                AegisLogo(44)
                Column(Modifier.weight(1f)) {
                    Text("Aegis SecOps Platform", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                    Text(activeServer?.serverUrl ?: "Offline-First Mode", style = MaterialTheme.typography.bodySmall)
                }
                Button(onClick = onAddServer) { Text("Add Server") }
            }
        }
        item {
            OutlinedTextField(
                value = query,
                onValueChange = { query = it },
                label = { Text("Global Offline Search") },
                leadingIcon = { Icon(Icons.Default.Search, contentDescription = null) },
                modifier = Modifier.fillMaxWidth()
            )
        }
        if (results.isNotEmpty()) {
            items(results) { r ->
                Card(modifier = Modifier.fillMaxWidth()) {
                    Column(Modifier.padding(12.dp)) {
                        Text("${r.entityType}: ${r.title}", fontWeight = FontWeight.Bold)
                        Text(r.snippet, style = MaterialTheme.typography.bodySmall)
                    }
                }
            }
        }
        item {
            Card(modifier = Modifier.fillMaxWidth()) {
                Row(Modifier.padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text("Backend Status", style = MaterialTheme.typography.labelSmall)
                        Text(backendStatus, fontWeight = FontWeight.Bold)
                    }
                    Text("${db.pendingSyncCount()} pending")
                }
            }
        }
        item {
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp), modifier = Modifier.fillMaxWidth()) {
                ElevatedCard(modifier = Modifier.weight(1f).clickable { onNavigate(AndroidNavModule.CYBERSECURITY) }) {
                    Column(Modifier.padding(16.dp)) {
                        Text("$findingsCount", style = MaterialTheme.typography.headlineMedium, fontWeight = FontWeight.Bold)
                        Text("Security Findings", style = MaterialTheme.typography.bodySmall)
                    }
                }
                ElevatedCard(modifier = Modifier.weight(1f).clickable { onNavigate(AndroidNavModule.PROJECTS) }) {
                    Column(Modifier.padding(16.dp)) {
                        Text("$tasksCount", style = MaterialTheme.typography.headlineMedium, fontWeight = FontWeight.Bold)
                        Text("Tasks", style = MaterialTheme.typography.bodySmall)
                    }
                }
                ElevatedCard(modifier = Modifier.weight(1f).clickable { onNavigate(AndroidNavModule.RACKLINE) }) {
                    Column(Modifier.padding(16.dp)) {
                        Text("$assetsCount", style = MaterialTheme.typography.headlineMedium, fontWeight = FontWeight.Bold)
                        Text("Assets", style = MaterialTheme.typography.bodySmall)
                    }
                }
            }
        }
    }
}

@Composable
private fun CybersecurityScreen(
    findings: List<SecurityFinding>,
    onSave: (SecurityFinding) -> Unit,
    onDelete: (String) -> Unit
) {
    var title by remember { mutableStateOf("") }
    var asset by remember { mutableStateOf("") }
    var editingFinding by remember { mutableStateOf<SecurityFinding?>(null) }

    LazyColumn(contentPadding = PaddingValues(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        item {
            Text("Engines: Wazuh, Suricata, Zeek, Nuclei, ZAP, Trivy, Greenbone, MobSF (via Docker Backend)", style = MaterialTheme.typography.bodySmall)
            OutlinedTextField(value = title, onValueChange = { title = it }, label = { Text("Finding Title") }, modifier = Modifier.fillMaxWidth())
            OutlinedTextField(value = asset, onValueChange = { asset = it }, label = { Text("Affected Asset") }, modifier = Modifier.fillMaxWidth())
            Button(
                onClick = {
                    if (title.isNotBlank() && asset.isNotBlank()) {
                        onSave(SecurityFinding(provenance = "local", title = title, severity = FindingSeverity.Medium, affectedAsset = asset, evidence = "Manual SecOps entry"))
                        title = ""; asset = ""
                    }
                },
                modifier = Modifier.padding(top = 8.dp).defaultMinSize(minHeight = 44.dp)
            ) { Text("Log Finding") }
        }
        items(findings, key = { it.id }) { f ->
            Card(modifier = Modifier.fillMaxWidth()) {
                Row(Modifier.padding(12.dp), verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text("${f.severity.name.uppercase()} • ${f.title}", fontWeight = FontWeight.Bold)
                        Text("Asset: ${f.affectedAsset} • ${f.status} • Source: ${f.provenance}", style = MaterialTheme.typography.bodySmall)
                    }
                    FilledTonalButton(onClick = { editingFinding = f }, modifier = Modifier.defaultMinSize(minHeight = 44.dp)) {
                        Text("Edit")
                    }
                }
            }
        }
    }

    editingFinding?.let { f ->
        var editTitle by remember(f.id) { mutableStateOf(f.title) }
        var editAsset by remember(f.id) { mutableStateOf(f.affectedAsset) }
        var editStatus by remember(f.id) { mutableStateOf(f.status) }
        var editEvidence by remember(f.id) { mutableStateOf(f.evidence) }
        AlertDialog(
            onDismissRequest = { editingFinding = null },
            title = { Text("Edit Security Finding") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(value = editTitle, onValueChange = { editTitle = it }, label = { Text("Title") })
                    OutlinedTextField(value = editAsset, onValueChange = { editAsset = it }, label = { Text("Asset") })
                    OutlinedTextField(value = editStatus, onValueChange = { editStatus = it }, label = { Text("Status (Open/Mitigated/Resolved)") })
                    OutlinedTextField(value = editEvidence, onValueChange = { editEvidence = it }, label = { Text("Evidence") })
                }
            },
            confirmButton = {
                Button(onClick = {
                    onSave(f.copy(title = editTitle, affectedAsset = editAsset, status = editStatus, evidence = editEvidence, version = f.version + 1))
                    editingFinding = null
                }, enabled = editTitle.isNotBlank()) { Text("Save") }
            },
            dismissButton = {
                Row {
                    TextButton(onClick = { onDelete(f.id); editingFinding = null }) {
                        Text("Delete", color = MaterialTheme.colorScheme.error)
                    }
                    TextButton(onClick = { editingFinding = null }) { Text("Cancel") }
                }
            }
        )
    }
}

@Composable
private fun VaultScreen(store: IsolatedVaultStore) {
    val context = LocalContext.current
    var masterPass by remember { mutableStateOf("") }
    var unlocked by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf("") }
    var importStatus by remember { mutableStateOf("") }
    var title by remember { mutableStateOf("") }
    var user by remember { mutableStateOf("") }
    var pass by remember { mutableStateOf("") }
    var pendingKdbxBytes by remember { mutableStateOf<ByteArray?>(null) }
    var kdbxPass by remember { mutableStateOf("") }
    var revealedIds by remember { mutableStateOf(setOf<String>()) }
    var editingRecord by remember { mutableStateOf<VaultRecord?>(null) }
    var recordsVersion by remember { mutableStateOf(0) }

    val kdbxExporter = rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("text/xml")) { uri ->
        if (uri != null) {
            val xml = KdbxImporter.exportKeePassXml(store.records)
            runCatching {
                context.contentResolver.openOutputStream(uri)?.use { it.write(xml.encodeToByteArray()) }
            }.onSuccess {
                importStatus = "Exported ${store.records.size} KeePass entries."
            }.onFailure {
                importStatus = "Export failed: ${it.message}"
            }
        }
    }

    val kdbxPicker = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri != null) {
            val bytes = runCatching { context.contentResolver.openInputStream(uri)?.use { it.readBytes() } }.getOrNull()
            if (bytes != null) {
                val text = runCatching { bytes.decodeToString() }.getOrNull()
                if (text != null && text.contains("<KeePassFile>")) {
                    runCatching { KdbxImporter.importData(bytes, "") }
                        .onSuccess { list ->
                            list.forEach { store.addRecord(it) }
                            importStatus = "Imported ${list.size} KeePass XML entries."
                        }
                        .onFailure { importStatus = "Import failed: ${it.message}" }
                } else {
                    pendingKdbxBytes = bytes
                }
            }
        }
    }

    if (pendingKdbxBytes != null) {
        AlertDialog(
            onDismissRequest = { pendingKdbxBytes = null; kdbxPass = "" },
            title = { Text("KeePass (.kdbx) Password") },
            text = {
                OutlinedTextField(value = kdbxPass, onValueChange = { kdbxPass = it }, label = { Text("Master Password") })
            },
            confirmButton = {
                Button(onClick = {
                    val data = pendingKdbxBytes
                    pendingKdbxBytes = null
                    if (data != null) {
                        runCatching { KdbxImporter.importData(data, kdbxPass) }
                            .onSuccess { list ->
                                list.forEach { store.addRecord(it) }
                                importStatus = "Imported ${list.size} KeePass (.kdbx) entries."
                            }
                            .onFailure { importStatus = "Decrypt failed: ${it.message}" }
                    }
                    kdbxPass = ""
                }) { Text("Decrypt & Import") }
            },
            dismissButton = {
                TextButton(onClick = { pendingKdbxBytes = null; kdbxPass = "" }) { Text("Cancel") }
            }
        )
    }

    Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        if (!unlocked) {
            Text("Zero-Knowledge Isolated Vault (AES-256-GCM)", fontWeight = FontWeight.Bold)
            OutlinedTextField(value = masterPass, onValueChange = { masterPass = it }, label = { Text("Master Password") }, modifier = Modifier.fillMaxWidth())
            if (error.isNotEmpty()) Text(error, color = MaterialTheme.colorScheme.error)
            Button(onClick = {
                runCatching { store.createOrUnlock(masterPass) }
                    .onSuccess { unlocked = true; error = ""; masterPass = "" }
                    .onFailure { error = "Invalid master password" }
            }, enabled = masterPass.length >= 6) {
                Text(if (store.exists) "Unlock Vault" else "Create Encrypted Vault")
            }
        } else {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Button(onClick = { store.lock(); unlocked = false }) { Text("Lock Vault") }
                OutlinedButton(onClick = { kdbxPicker.launch(arrayOf("*/*")) }) { Text("Open KeePass") }
                if (store.records.isNotEmpty()) {
                    OutlinedButton(onClick = { kdbxExporter.launch("aegis-vault-export.xml") }) { Text("Export XML") }
                }
            }
            if (importStatus.isNotEmpty()) Text(importStatus, color = MaterialTheme.colorScheme.primary, style = MaterialTheme.typography.bodySmall)
            OutlinedTextField(value = title, onValueChange = { title = it }, label = { Text("Record Title") }, modifier = Modifier.fillMaxWidth())
            OutlinedTextField(value = user, onValueChange = { user = it }, label = { Text("Username") }, modifier = Modifier.fillMaxWidth())
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedTextField(value = pass, onValueChange = { pass = it }, label = { Text("Password") }, modifier = Modifier.weight(1f))
                Button(onClick = { pass = CryptoEngine.generatePassword() }) { Text("Gen") }
            }
            Button(onClick = {
                if (title.isNotBlank()) {
                    store.addRecord(VaultRecord(title = title, username = user, password = pass))
                    title = ""; user = ""; pass = ""
                    recordsVersion++
                }
            }) { Text("Save Record") }
            val currentRecords = remember(recordsVersion, store.records.size, importStatus) { store.records }
            LazyColumn {
                items(currentRecords, key = { it.id }) { rec ->
                    val isRevealed = revealedIds.contains(rec.id)
                    Card(Modifier.fillMaxWidth().padding(vertical = 4.dp)) {
                        Column(Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Text(rec.title, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
                                FilledTonalButton(
                                    onClick = { editingRecord = rec },
                                    modifier = Modifier.defaultMinSize(minWidth = 64.dp, minHeight = 44.dp)
                                ) { Text("Edit") }
                            }
                            if (rec.username.isNotBlank()) {
                                Text("User: ${rec.username}", style = MaterialTheme.typography.bodySmall)
                            }
                            if (rec.password.isNotBlank()) {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    Text(
                                        text = if (isRevealed) rec.password else "•".repeat(rec.password.length.coerceIn(8, 16)),
                                        fontFamily = FontFamily.Monospace,
                                        style = MaterialTheme.typography.bodyMedium,
                                        modifier = Modifier.weight(1f)
                                    )
                                    FilledTonalButton(
                                        onClick = {
                                            revealedIds = if (isRevealed) revealedIds - rec.id else revealedIds + rec.id
                                        },
                                        modifier = Modifier.defaultMinSize(minWidth = 64.dp, minHeight = 44.dp)
                                    ) {
                                        Text(if (isRevealed) "Hide" else "Show")
                                    }
                                }
                            }
                            if (rec.url.isNotBlank()) {
                                Text(rec.url, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.primary)
                            }
                        }
                    }
                }
            }
        }
    }

    editingRecord?.let { rec ->
        var editTitle by remember(rec.id) { mutableStateOf(rec.title) }
        var editUser by remember(rec.id) { mutableStateOf(rec.username) }
        var editPass by remember(rec.id) { mutableStateOf(rec.password) }
        var editUrl by remember(rec.id) { mutableStateOf(rec.url) }
        var editNotes by remember(rec.id) { mutableStateOf(rec.notes) }
        AlertDialog(
            onDismissRequest = { editingRecord = null },
            title = { Text("Edit KeePass / Vault Record") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(value = editTitle, onValueChange = { editTitle = it }, label = { Text("Title") })
                    OutlinedTextField(value = editUser, onValueChange = { editUser = it }, label = { Text("Username") })
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                        OutlinedTextField(value = editPass, onValueChange = { editPass = it }, label = { Text("Password") }, modifier = Modifier.weight(1f))
                        Button(onClick = { editPass = CryptoEngine.generatePassword() }) { Text("Gen") }
                    }
                    OutlinedTextField(value = editUrl, onValueChange = { editUrl = it }, label = { Text("URL") })
                    OutlinedTextField(value = editNotes, onValueChange = { editNotes = it }, label = { Text("Notes") })
                }
            },
            confirmButton = {
                Button(onClick = {
                    store.updateRecord(rec.copy(title = editTitle, username = editUser, password = editPass, url = editUrl, notes = editNotes))
                    recordsVersion++
                    importStatus = "Updated '$editTitle'."
                    editingRecord = null
                }, enabled = editTitle.isNotBlank()) { Text("Save") }
            },
            dismissButton = {
                Row {
                    TextButton(onClick = {
                        store.deleteRecord(rec.id)
                        recordsVersion++
                        importStatus = "Deleted '${rec.title}'."
                        editingRecord = null
                    }) { Text("Delete", color = MaterialTheme.colorScheme.error) }
                    TextButton(onClick = { editingRecord = null }) { Text("Cancel") }
                }
            }
        )
    }
}

@Composable
private fun AuthenticatorScreen(
    accounts: List<OtpAccount>,
    onAdd: (OtpAccount) -> Unit,
    onUpdate: (OtpAccount) -> Unit,
    onDelete: (String) -> Unit
) {
    val context = LocalContext.current
    var epochSec by remember { mutableStateOf(System.currentTimeMillis() / 1000L) }
    var issuer by remember { mutableStateOf("") }
    var secret by remember { mutableStateOf("") }
    var uriInput by remember { mutableStateOf("") }
    var showQrScanner by remember { mutableStateOf(false) }
    var importMsg by remember { mutableStateOf("") }
    var editingOtp by remember { mutableStateOf<OtpAccount?>(null) }
    var pending2FasBytes by remember { mutableStateOf<ByteArray?>(null) }
    var twoFasPass by remember { mutableStateOf("") }

    val twoFaPicker = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri != null) {
            val bytes = runCatching { context.contentResolver.openInputStream(uri)?.use { it.readBytes() } }.getOrNull()
            if (bytes != null) {
                if (AuthenticatorImporter.isEncrypted2Fas(bytes)) {
                    pending2FasBytes = bytes
                } else {
                    val imported = AuthenticatorImporter.importFromFileBytes(bytes)
                    imported.forEach { onAdd(it) }
                    importMsg = if (imported.isNotEmpty()) {
                        "Imported ${imported.size} 2FA account(s) (2FAS / Google / Microsoft)."
                    } else {
                        "No valid 2FA accounts found in file."
                    }
                }
            }
        }
    }

    if (pending2FasBytes != null) {
        AlertDialog(
            onDismissRequest = { pending2FasBytes = null; twoFasPass = "" },
            title = { Text("2FAS Backup Password") },
            text = {
                OutlinedTextField(value = twoFasPass, onValueChange = { twoFasPass = it }, label = { Text("Backup Password") })
            },
            confirmButton = {
                Button(onClick = {
                    val data = pending2FasBytes
                    pending2FasBytes = null
                    if (data != null) {
                        runCatching { AuthenticatorImporter.importEncrypted2Fas(data, twoFasPass) }
                            .onSuccess { list ->
                                list.forEach { onAdd(it) }
                                importMsg = "Imported ${list.size} account(s) from encrypted .2fas backup."
                            }
                            .onFailure { importMsg = "Decrypt failed: ${it.message}" }
                    }
                    twoFasPass = ""
                }) { Text("Decrypt & Import") }
            },
            dismissButton = {
                TextButton(onClick = { pending2FasBytes = null; twoFasPass = "" }) { Text("Cancel") }
            }
        )
    }

    if (showQrScanner) {
        QrScannerDialog(
            onDismiss = { showQrScanner = false },
            onQrScanned = { raw ->
                showQrScanner = false
                if (raw.startsWith("otpauth-migration://", ignoreCase = true)) {
                    val list = AuthenticatorImporter.parseGoogleMigrationUri(raw)
                    list.forEach { onAdd(it) }
                    importMsg = "Imported ${list.size} account(s) from Google Authenticator QR."
                } else {
                    val acc = AuthenticatorImporter.parseOtpAuthUri(raw)
                    if (acc != null) {
                        onAdd(acc)
                        importMsg = "Added ${acc.issuer} (${acc.accountName})."
                    } else {
                        importMsg = "Unsupported QR code."
                    }
                }
            }
        )
    }

    LaunchedEffect(Unit) {
        while (true) {
            epochSec = System.currentTimeMillis() / 1000L
            delay(1000L)
        }
    }

    LazyColumn(contentPadding = PaddingValues(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        item {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Button(onClick = { showQrScanner = true }) { Text("Scan QR") }
                OutlinedButton(onClick = { twoFaPicker.launch(arrayOf("*/*")) }) { Text("Import 2FAS/Google/MS") }
            }
            if (importMsg.isNotEmpty()) Text(importMsg, color = MaterialTheme.colorScheme.primary, style = MaterialTheme.typography.bodySmall)
            OutlinedTextField(value = uriInput, onValueChange = { uriInput = it }, label = { Text("Paste otpauth:// or otpauth-migration://") }, modifier = Modifier.fillMaxWidth())
            Button(onClick = {
                if (uriInput.startsWith("otpauth-migration://", ignoreCase = true)) {
                    val list = AuthenticatorImporter.parseGoogleMigrationUri(uriInput)
                    list.forEach { onAdd(it) }
                    importMsg = "Imported ${list.size} Google Authenticator account(s)."
                    uriInput = ""
                } else {
                    AuthenticatorImporter.parseOtpAuthUri(uriInput)?.let {
                        onAdd(it)
                        importMsg = "Added ${it.issuer}."
                        uriInput = ""
                    }
                }
            }, enabled = uriInput.isNotBlank()) { Text("Import URI") }
            HorizontalDivider(modifier = Modifier.padding(vertical = 4.dp))
            OutlinedTextField(value = issuer, onValueChange = { issuer = it }, label = { Text("Issuer") }, modifier = Modifier.fillMaxWidth())
            OutlinedTextField(value = secret, onValueChange = { secret = it }, label = { Text("Base32 Secret") }, modifier = Modifier.fillMaxWidth())
            Button(onClick = {
                if (issuer.isNotBlank() && TotpGenerator.decodeBase32(secret) != null) {
                    onAdd(OtpAccount(issuer = issuer, accountName = "user", secretBase32 = secret))
                    issuer = ""; secret = ""
                }
            }, modifier = Modifier.padding(top = 6.dp)) { Text("Add TOTP") }
        }
        items(accounts, key = { it.id }) { acc ->
            Card(Modifier.fillMaxWidth()) {
                Row(Modifier.padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text(acc.issuer, fontWeight = FontWeight.Bold)
                        Text(acc.accountName, style = MaterialTheme.typography.bodySmall)
                    }
                    Column(horizontalAlignment = Alignment.End, modifier = Modifier.padding(end = 8.dp)) {
                        Text(TotpGenerator.generateCode(acc, epochSec), style = MaterialTheme.typography.headlineSmall, fontFamily = FontFamily.Monospace)
                        Text("${TotpGenerator.secondsRemaining(acc.period, epochSec)}s", style = MaterialTheme.typography.bodySmall)
                    }
                    FilledTonalButton(onClick = { editingOtp = acc }, modifier = Modifier.defaultMinSize(minHeight = 44.dp)) {
                        Text("Edit")
                    }
                }
            }
        }
    }

    editingOtp?.let { otp ->
        var editIssuer by remember(otp.id) { mutableStateOf(otp.issuer) }
        var editAccount by remember(otp.id) { mutableStateOf(otp.accountName) }
        AlertDialog(
            onDismissRequest = { editingOtp = null },
            title = { Text("Edit 2FA Account") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(value = editIssuer, onValueChange = { editIssuer = it }, label = { Text("Issuer") })
                    OutlinedTextField(value = editAccount, onValueChange = { editAccount = it }, label = { Text("Account") })
                }
            },
            confirmButton = {
                Button(onClick = {
                    onUpdate(otp.copy(issuer = editIssuer, accountName = editAccount))
                    editingOtp = null
                }, enabled = editIssuer.isNotBlank()) { Text("Save") }
            },
            dismissButton = {
                Row {
                    TextButton(onClick = { onDelete(otp.id); editingOtp = null }) {
                        Text("Delete", color = MaterialTheme.colorScheme.error)
                    }
                    TextButton(onClick = { editingOtp = null }) { Text("Cancel") }
                }
            }
        )
    }
}

@Composable
private fun ProjectsScreen(
    tasks: List<ProjectTask>,
    onSave: (ProjectTask) -> Unit,
    onDelete: (String) -> Unit
) {
    var title by remember { mutableStateOf("") }
    var editingTask by remember { mutableStateOf<ProjectTask?>(null) }

    LazyColumn(contentPadding = PaddingValues(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        item {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                OutlinedTextField(value = title, onValueChange = { title = it }, label = { Text("New Task") }, modifier = Modifier.weight(1f))
                Button(
                    onClick = {
                        if (title.isNotBlank()) {
                            onSave(ProjectTask(projectName = "Aegis Core", title = title))
                            title = ""
                        }
                    },
                    modifier = Modifier.defaultMinSize(minHeight = 48.dp)
                ) { Text("Add") }
            }
        }
        items(tasks, key = { it.id }) { t ->
            Card(Modifier.fillMaxWidth()) {
                Row(Modifier.padding(12.dp), verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text("${t.projectName} • ${t.column.label} • ${t.priority.name}", style = MaterialTheme.typography.labelSmall)
                        Text(t.title, fontWeight = FontWeight.Bold)
                    }
                    FilledTonalButton(onClick = { editingTask = t }, modifier = Modifier.defaultMinSize(minHeight = 44.dp)) {
                        Text("Edit")
                    }
                }
            }
        }
    }

    editingTask?.let { t ->
        var editProj by remember(t.id) { mutableStateOf(t.projectName) }
        var editTitle by remember(t.id) { mutableStateOf(t.title) }
        var editCol by remember(t.id) { mutableStateOf(t.column) }
        AlertDialog(
            onDismissRequest = { editingTask = null },
            title = { Text("Edit Task") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(value = editProj, onValueChange = { editProj = it }, label = { Text("Project") })
                    OutlinedTextField(value = editTitle, onValueChange = { editTitle = it }, label = { Text("Title") })
                    Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                        TaskColumn.entries.forEach { col ->
                            FilterChip(selected = editCol == col, onClick = { editCol = col }, label = { Text(col.label) })
                        }
                    }
                }
            },
            confirmButton = {
                Button(onClick = {
                    onSave(t.copy(projectName = editProj, title = editTitle, column = editCol, version = t.version + 1))
                    editingTask = null
                }, enabled = editTitle.isNotBlank()) { Text("Save") }
            },
            dismissButton = {
                Row {
                    TextButton(onClick = { onDelete(t.id); editingTask = null }) {
                        Text("Delete", color = MaterialTheme.colorScheme.error)
                    }
                    TextButton(onClick = { editingTask = null }) { Text("Cancel") }
                }
            }
        )
    }
}

@Composable
private fun RacklineScreen(
    assets: List<InfrastructureAsset>,
    onSave: (InfrastructureAsset) -> Unit,
    onDelete: (String) -> Unit
) {
    var showAddAsset by remember { mutableStateOf(false) }
    var editingAsset by remember { mutableStateOf<InfrastructureAsset?>(null) }

    LazyColumn(contentPadding = PaddingValues(16.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        item {
            Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth().padding(bottom = 8.dp)) {
                Text("Rack-A1 Elevation (42U)", fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
                Button(onClick = { showAddAsset = true }, modifier = Modifier.defaultMinSize(minHeight = 44.dp)) {
                    Text("+ Add Asset")
                }
            }
        }
        items(assets, key = { it.id }) { a ->
            Card(Modifier.fillMaxWidth()) {
                Row(Modifier.padding(12.dp), verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text("${a.assetTag} • ${a.name}", fontWeight = FontWeight.Bold)
                        Text("${a.category} • U${a.rackUnitStart ?: "-"} • ${a.ipAddress ?: "No IP"}", style = MaterialTheme.typography.bodySmall)
                    }
                    FilledTonalButton(onClick = { editingAsset = a }, modifier = Modifier.defaultMinSize(minHeight = 44.dp)) {
                        Text("Edit")
                    }
                }
            }
        }
        items((1..42).reversed().toList()) { u ->
            val asset = assets.firstOrNull {
                val start = it.rackUnitStart ?: 0
                val h = it.rackUnitHeight ?: 1
                u in start until (start + h)
            }
            Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
                Text("U%02d".format(u), fontFamily = FontFamily.Monospace, modifier = Modifier.width(38.dp))
                if (asset != null) {
                    Box(Modifier.weight(1f).background(MaterialTheme.colorScheme.primary.copy(alpha = 0.25f), RoundedCornerShape(6.dp)).padding(8.dp)) {
                        Text("${asset.name} (${asset.ipAddress ?: ""})", fontWeight = FontWeight.Bold)
                    }
                } else {
                    Box(Modifier.weight(1f).height(24.dp).background(Color.Gray.copy(alpha = 0.12f), RoundedCornerShape(4.dp)))
                }
            }
        }
    }

    if (showAddAsset) {
        var tag by remember { mutableStateOf("AST-003") }
        var name by remember { mutableStateOf("") }
        var cat by remember { mutableStateOf("Server") }
        var ip by remember { mutableStateOf("") }
        var unitStr by remember { mutableStateOf("32") }
        AlertDialog(
            onDismissRequest = { showAddAsset = false },
            title = { Text("Add Infrastructure Asset") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(value = tag, onValueChange = { tag = it }, label = { Text("Asset Tag") })
                    OutlinedTextField(value = name, onValueChange = { name = it }, label = { Text("Name") })
                    OutlinedTextField(value = cat, onValueChange = { cat = it }, label = { Text("Category") })
                    OutlinedTextField(value = ip, onValueChange = { ip = it }, label = { Text("IP Address") })
                    OutlinedTextField(value = unitStr, onValueChange = { unitStr = it }, label = { Text("Rack Unit (1-42)") })
                }
            },
            confirmButton = {
                Button(onClick = {
                    onSave(InfrastructureAsset(assetTag = tag, name = name, category = cat, rackName = "Rack-A1", rackUnitStart = unitStr.toIntOrNull() ?: 1, rackUnitHeight = 1, ipAddress = ip.ifBlank { null }))
                    showAddAsset = false
                }, enabled = name.isNotBlank()) { Text("Save") }
            },
            dismissButton = { TextButton(onClick = { showAddAsset = false }) { Text("Cancel") } }
        )
    }

    editingAsset?.let { a ->
        var name by remember(a.id) { mutableStateOf(a.name) }
        var ip by remember(a.id) { mutableStateOf(a.ipAddress ?: "") }
        var status by remember(a.id) { mutableStateOf(a.status) }
        AlertDialog(
            onDismissRequest = { editingAsset = null },
            title = { Text("Edit Asset") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(value = name, onValueChange = { name = it }, label = { Text("Name") })
                    OutlinedTextField(value = ip, onValueChange = { ip = it }, label = { Text("IP Address") })
                    OutlinedTextField(value = status, onValueChange = { status = it }, label = { Text("Status") })
                }
            },
            confirmButton = {
                Button(onClick = {
                    onSave(a.copy(name = name, ipAddress = ip.ifBlank { null }, status = status, version = a.version + 1))
                    editingAsset = null
                }, enabled = name.isNotBlank()) { Text("Save") }
            },
            dismissButton = {
                Row {
                    TextButton(onClick = { onDelete(a.id); editingAsset = null }) {
                        Text("Delete", color = MaterialTheme.colorScheme.error)
                    }
                    TextButton(onClick = { editingAsset = null }) { Text("Cancel") }
                }
            }
        )
    }
}

@Composable
private fun BitChatScreen(hardwareLab: AndroidHardwareLabManager) {
    val bleStatus by hardwareLab.bleStatus.collectAsState()
    val peers by hardwareLab.peers.collectAsState()
    val messages by hardwareLab.messages.collectAsState()
    var draft by remember { mutableStateOf("") }

    Column(Modifier.padding(16.dp).fillMaxSize()) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            Button(onClick = { hardwareLab.startBleScan() }) { Text("Scan BLE") }
            Button(onClick = { hardwareLab.stopBleScan() }) { Text("Stop") }
            Text(bleStatus, style = MaterialTheme.typography.bodySmall)
        }
        LazyColumn(Modifier.weight(1f).padding(vertical = 8.dp)) {
            items(peers) { p -> Text("${p.name} (${p.rssi} dBm)") }
            items(messages) { m ->
                Card(Modifier.fillMaxWidth().padding(vertical = 4.dp)) {
                    Column(Modifier.padding(10.dp)) {
                        Text("${m.senderName} • Encrypted", style = MaterialTheme.typography.labelSmall)
                        Text(m.body)
                    }
                }
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            OutlinedTextField(value = draft, onValueChange = { draft = it }, label = { Text("Offline Mesh Message") }, modifier = Modifier.weight(1f))
            Button(onClick = {
                if (draft.isNotBlank()) { hardwareLab.sendLocalMeshMessage(draft); draft = "" }
            }) { Text("Send") }
        }
    }
}

@Composable
private fun ItToolsScreen() {
    var input by remember { mutableStateOf("Hello Aegis") }
    var cidr by remember { mutableStateOf("192.168.1.10/24") }
    val hashes = remember(input) { ItToolsEngine.hashes(input) }
    val subnet = remember(cidr) { ItToolsEngine.calculateIpv4Subnet(cidr) }

    LazyColumn(contentPadding = PaddingValues(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        item {
            OutlinedTextField(value = input, onValueChange = { input = it }, label = { Text("Input Text") }, modifier = Modifier.fillMaxWidth())
            hashes.forEach { (k, v) ->
                Text("$k: $v", fontFamily = FontFamily.Monospace, style = MaterialTheme.typography.bodySmall)
            }
            Text("Base64: ${ItToolsEngine.base64Encode(input)}", fontFamily = FontFamily.Monospace, style = MaterialTheme.typography.bodySmall)
        }
        item {
            HorizontalDivider()
            OutlinedTextField(value = cidr, onValueChange = { cidr = it }, label = { Text("IPv4 CIDR") }, modifier = Modifier.fillMaxWidth())
            if (subnet != null) {
                Text("Network: ${subnet.network} • Broadcast: ${subnet.broadcast} • Usable: ${subnet.usableHosts}")
            }
        }
    }
}

@Composable
private fun ApiStudioScreen() {
    var url by remember { mutableStateOf("https://httpbin.org/get") }
    var responseText by remember { mutableStateOf("") }
    val scope = rememberCoroutineScope()

    Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        OutlinedTextField(value = url, onValueChange = { url = it }, label = { Text("GET URL") }, modifier = Modifier.fillMaxWidth())
        Button(onClick = {
            scope.launch {
                val res = ApiStudioEngine.execute(ApiRequestSpec(url = url))
                responseText = if (res.error != null) "Error: ${res.error}" else "Status ${res.statusCode} (${res.durationMs}ms)\n\n${res.body}"
            }
        }) { Text("Send Request") }
        LazyColumn { item { Text(responseText, fontFamily = FontFamily.Monospace, style = MaterialTheme.typography.bodySmall) } }
    }
}

@Composable
private fun DiagramStudioScreen(accent: Color) {
    Column(Modifier.padding(16.dp)) {
        Text("Native Vector Diagram Canvas (No WebView)", fontWeight = FontWeight.Bold)
        Canvas(modifier = Modifier.fillMaxWidth().height(320.dp).padding(top = 12.dp)) {
            drawLine(Color.Gray, Offset(240f, 90f), Offset(240f, 220f), strokeWidth = 5f)
            drawRoundRect(accent.copy(alpha = 0.25f), topLeft = Offset(120f, 40f), size = Size(240f, 80f), cornerRadius = CornerRadius(16f, 16f))
            drawRoundRect(accent.copy(alpha = 0.25f), topLeft = Offset(120f, 200f), size = Size(240f, 80f), cornerRadius = CornerRadius(16f, 16f))
        }
    }
}

@Composable
private fun KnowledgeScreen() {
    val entries = listOf(
        "Ubuntu / Debian APT" to "sudo apt update && sudo apt upgrade -y",
        "RHEL / Rocky DNF" to "sudo dnf upgrade --security",
        "Proxmox VE" to "qm list | pct list",
        "Systemd Audit" to "systemd-analyze security ssh.service"
    )
    LazyColumn(contentPadding = PaddingValues(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        items(entries) { (t, cmd) ->
            Card(Modifier.fillMaxWidth()) {
                Column(Modifier.padding(12.dp)) {
                    Text(t, fontWeight = FontWeight.Bold)
                    Text(cmd, fontFamily = FontFamily.Monospace, style = MaterialTheme.typography.bodySmall)
                }
            }
        }
    }
}

@Composable
private fun HardwareLabScreen(hardwareLab: AndroidHardwareLabManager) {
    Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Text("NFC Hardware Present: ${hardwareLab.isNfcAvailable}")
        Text("NFC Enabled: ${hardwareLab.isNfcEnabled}")
        Text("BLE Status: ${hardwareLab.bleStatus.collectAsState().value}")
        Text("Android Hardware Lab supports NDEF tag inspection, BLE GATT scanning, and CameraX QR without root/Shizuku.", style = MaterialTheme.typography.bodySmall)
    }
}

@Composable
private fun SettingsScreen(
    language: AppLanguage,
    onLanguageChange: (AppLanguage) -> Unit,
    darkTheme: Boolean,
    onThemeChange: (Boolean) -> Unit,
    accent: AccentPreset,
    onAccentChange: (AccentPreset) -> Unit,
    servers: List<DockerServerEntry>,
    selectedServerId: String?,
    onSelectServer: (String) -> Unit,
    onAddServer: () -> Unit,
    onEditServer: (DockerServerEntry) -> Unit,
    onDeleteServer: (String) -> Unit,
    onPairActive: () -> Unit,
    onSyncNow: () -> Unit,
    backendStatus: String
) {
    LazyColumn(contentPadding = PaddingValues(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        item {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                AegisLogo(48)
                Column {
                    Text("Aegis SecOps", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                    Text("Unified Native IT & Cybersecurity Platform", style = MaterialTheme.typography.bodySmall)
                }
            }
        }
        item {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("Dark Theme", modifier = Modifier.weight(1f))
                Switch(checked = darkTheme, onCheckedChange = onThemeChange)
            }
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                AppLanguage.entries.forEach { lang ->
                    FilterChip(selected = language == lang, onClick = { onLanguageChange(lang) }, label = { Text(lang.displayName) })
                }
            }
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                AccentPreset.entries.take(3).forEach { preset ->
                    FilterChip(selected = accent == preset, onClick = { onAccentChange(preset) }, label = { Text(preset.label) })
                }
            }
        }
        item {
            HorizontalDivider()
            Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
                Text("Docker Backend Servers (${servers.size})", fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
                Button(onClick = onAddServer) { Text("Add Server") }
            }
            Text("Status: $backendStatus", style = MaterialTheme.typography.bodySmall)
        }
        items(servers) { srv ->
            Card(Modifier.fillMaxWidth()) {
                Column(Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(srv.name, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
                        if (selectedServerId == srv.id) {
                            Text("Active", color = MaterialTheme.colorScheme.primary, style = MaterialTheme.typography.labelSmall)
                        }
                    }
                    Text(srv.serverUrl, style = MaterialTheme.typography.bodySmall)
                    Text("Profiles: ${srv.enabledProfiles.joinToString(", ")}", style = MaterialTheme.typography.labelSmall)
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                        Button(
                            onClick = { onSelectServer(srv.id) },
                            modifier = Modifier.weight(1f).defaultMinSize(minHeight = 44.dp)
                        ) { Text("Test / Use") }
                        FilledTonalButton(
                            onClick = { onEditServer(srv) },
                            modifier = Modifier.weight(1f).defaultMinSize(minHeight = 44.dp)
                        ) { Text("Edit") }
                    }
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                        if (selectedServerId == srv.id) {
                            FilledTonalButton(
                                onClick = onPairActive,
                                modifier = Modifier.weight(1f).defaultMinSize(minHeight = 44.dp)
                            ) { Text(if (srv.isPaired) "Re-Pair" else "Pair Device") }
                            FilledTonalButton(
                                onClick = onSyncNow,
                                modifier = Modifier.weight(1f).defaultMinSize(minHeight = 44.dp)
                            ) { Text("Sync Now") }
                        }
                        OutlinedButton(
                            onClick = { onDeleteServer(srv.id) },
                            modifier = Modifier.weight(1f).defaultMinSize(minHeight = 44.dp)
                        ) { Text("Remove") }
                    }
                }
            }
        }
    }
}
