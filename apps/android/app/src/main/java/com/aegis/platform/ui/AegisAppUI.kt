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
import com.aegis.platform.core.*
import com.aegis.platform.database.LocalDatabase
import com.aegis.platform.hardware.AndroidHardwareLabManager
import com.aegis.platform.networking.*
import com.aegis.platform.security.*
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.io.File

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
    KNOWLEDGE("Knowledge", Icons.Default.MenuBook),
    HARDWARE("Hardware Lab", Icons.Default.Nfc),
    SETTINGS("Admin & Settings", Icons.Default.Settings)
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AegisPlatformApp(
    db: LocalDatabase,
    vaultFile: File,
    hardwareLab: AndroidHardwareLabManager
) {
    var selectedModule by remember { mutableStateOf(AndroidNavModule.DASHBOARD) }
    var language by remember { mutableStateOf(AppLanguage.ENGLISH) }
    var accent by remember { mutableStateOf(AccentPreset.CYBER_CYAN) }
    var darkTheme by remember { mutableStateOf(true) }
    var serverUrl by remember { mutableStateOf("") }
    var backendStatus by remember { mutableStateOf("Disconnected (Offline-First)") }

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
                        Text("Aegis SecOps", style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold, modifier = Modifier.padding(16.dp))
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
                    }
                ) { padding ->
                    Box(modifier = Modifier.padding(padding).fillMaxSize()) {
                        when (selectedModule) {
                            AndroidNavModule.DASHBOARD -> DashboardScreen(
                                db = db,
                                backendStatus = backendStatus,
                                findingsCount = findings.size,
                                tasksCount = tasks.size,
                                assetsCount = assets.size,
                                onNavigate = { selectedModule = it }
                            )
                            AndroidNavModule.CYBERSECURITY -> CybersecurityScreen(findings) { f ->
                                db.upsertFinding(f)
                                findings = db.fetchFindings()
                            }
                            AndroidNavModule.VAULT -> VaultScreen(IsolatedVaultStore(vaultFile))
                            AndroidNavModule.AUTHENTICATOR -> AuthenticatorScreen(otpAccounts) { acc ->
                                otpAccounts = otpAccounts + acc
                            }
                            AndroidNavModule.PROJECTS -> ProjectsScreen(tasks) { t ->
                                db.upsertTask(t)
                                tasks = db.fetchTasks()
                            }
                            AndroidNavModule.RACKLINE -> RacklineScreen(assets)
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
                                serverUrl = serverUrl,
                                onServerUrlChange = { serverUrl = it },
                                backendStatus = backendStatus
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun DashboardScreen(
    db: LocalDatabase,
    backendStatus: String,
    findingsCount: Int,
    tasksCount: Int,
    assetsCount: Int,
    onNavigate: (AndroidNavModule) -> Unit
) {
    var query by remember { mutableStateOf("") }
    val results = remember(query) { db.search(query) }

    LazyColumn(contentPadding = PaddingValues(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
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
private fun CybersecurityScreen(findings: List<SecurityFinding>, onAdd: (SecurityFinding) -> Unit) {
    var title by remember { mutableStateOf("") }
    var asset by remember { mutableStateOf("") }
    LazyColumn(contentPadding = PaddingValues(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        item {
            Text("Engines: Wazuh, Suricata, Zeek, Nuclei, ZAP, Trivy, Greenbone, MobSF (via Docker Backend)", style = MaterialTheme.typography.bodySmall)
            OutlinedTextField(value = title, onValueChange = { title = it }, label = { Text("Finding Title") }, modifier = Modifier.fillMaxWidth())
            OutlinedTextField(value = asset, onValueChange = { asset = it }, label = { Text("Affected Asset") }, modifier = Modifier.fillMaxWidth())
            Button(
                onClick = {
                    if (title.isNotBlank() && asset.isNotBlank()) {
                        onAdd(SecurityFinding(provenance = "local", title = title, severity = FindingSeverity.Medium, affectedAsset = asset, evidence = "Manual SecOps entry"))
                        title = ""; asset = ""
                    }
                },
                modifier = Modifier.padding(top = 8.dp)
            ) { Text("Log Finding") }
        }
        items(findings) { f ->
            Card(modifier = Modifier.fillMaxWidth()) {
                Column(Modifier.padding(12.dp)) {
                    Text("${f.severity.name.uppercase()} • ${f.title}", fontWeight = FontWeight.Bold)
                    Text("Asset: ${f.affectedAsset} • Source: ${f.provenance}", style = MaterialTheme.typography.bodySmall)
                }
            }
        }
    }
}

@Composable
private fun VaultScreen(store: IsolatedVaultStore) {
    var masterPass by remember { mutableStateOf("") }
    var unlocked by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf("") }
    var title by remember { mutableStateOf("") }
    var user by remember { mutableStateOf("") }
    var pass by remember { mutableStateOf("") }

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
            Button(onClick = { store.lock(); unlocked = false }) { Text("Lock Vault") }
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
                }
            }) { Text("Save Record") }
            LazyColumn {
                items(store.records) { rec ->
                    Card(Modifier.fillMaxWidth().padding(vertical = 4.dp)) {
                        Column(Modifier.padding(12.dp)) {
                            Text(rec.title, fontWeight = FontWeight.Bold)
                            Text(rec.username, style = MaterialTheme.typography.bodySmall)
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun AuthenticatorScreen(accounts: List<OtpAccount>, onAdd: (OtpAccount) -> Unit) {
    var epochSec by remember { mutableStateOf(System.currentTimeMillis() / 1000L) }
    var issuer by remember { mutableStateOf("") }
    var secret by remember { mutableStateOf("") }

    LaunchedEffect(Unit) {
        while (true) {
            epochSec = System.currentTimeMillis() / 1000L
            delay(1000L)
        }
    }

    LazyColumn(contentPadding = PaddingValues(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        item {
            OutlinedTextField(value = issuer, onValueChange = { issuer = it }, label = { Text("Issuer") }, modifier = Modifier.fillMaxWidth())
            OutlinedTextField(value = secret, onValueChange = { secret = it }, label = { Text("Base32 Secret") }, modifier = Modifier.fillMaxWidth())
            Button(onClick = {
                if (issuer.isNotBlank() && TotpGenerator.decodeBase32(secret) != null) {
                    onAdd(OtpAccount(issuer = issuer, accountName = "user", secretBase32 = secret))
                    issuer = ""; secret = ""
                }
            }, modifier = Modifier.padding(top = 6.dp)) { Text("Add TOTP") }
        }
        items(accounts) { acc ->
            Card(Modifier.fillMaxWidth()) {
                Row(Modifier.padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text(acc.issuer, fontWeight = FontWeight.Bold)
                        Text(acc.accountName, style = MaterialTheme.typography.bodySmall)
                    }
                    Column(horizontalAlignment = Alignment.End) {
                        Text(TotpGenerator.generateCode(acc, epochSec), style = MaterialTheme.typography.headlineSmall, fontFamily = FontFamily.Monospace)
                        Text("${TotpGenerator.secondsRemaining(acc.period, epochSec)}s", style = MaterialTheme.typography.bodySmall)
                    }
                }
            }
        }
    }
}

@Composable
private fun ProjectsScreen(tasks: List<ProjectTask>, onAdd: (ProjectTask) -> Unit) {
    var title by remember { mutableStateOf("") }
    LazyColumn(contentPadding = PaddingValues(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        item {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedTextField(value = title, onValueChange = { title = it }, label = { Text("New Task") }, modifier = Modifier.weight(1f))
                Button(onClick = {
                    if (title.isNotBlank()) {
                        onAdd(ProjectTask(projectName = "Aegis Core", title = title))
                        title = ""
                    }
                }) { Text("Add") }
            }
        }
        items(tasks) { t ->
            Card(Modifier.fillMaxWidth()) {
                Column(Modifier.padding(12.dp)) {
                    Text("${t.projectName} • ${t.column.label}", style = MaterialTheme.typography.labelSmall)
                    Text(t.title, fontWeight = FontWeight.Bold)
                }
            }
        }
    }
}

@Composable
private fun RacklineScreen(assets: List<InfrastructureAsset>) {
    LazyColumn(contentPadding = PaddingValues(16.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
        item { Text("Rack-A1 Elevation (42U)", fontWeight = FontWeight.Bold, modifier = Modifier.padding(bottom = 8.dp)) }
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
    serverUrl: String,
    onServerUrlChange: (String) -> Unit,
    backendStatus: String
) {
    Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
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
        OutlinedTextField(value = serverUrl, onValueChange = onServerUrlChange, label = { Text("Backend Gateway URL") }, modifier = Modifier.fillMaxWidth())
        Text("Status: $backendStatus", style = MaterialTheme.typography.bodySmall)
    }
}
