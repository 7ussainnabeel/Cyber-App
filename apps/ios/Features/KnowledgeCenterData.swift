import Foundation

public struct ReferenceEntry: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let category: String // "Linux Distro", "Linux Topic", "Language", "Framework"
    public let difficulty: String
    public let summary: String
    public let syntax: String
    public let examples: [String]
    public let securityNote: String
    public let isDestructive: Bool
    public let tags: [String]
}

public enum KnowledgeCatalog {
    public static let entries: [ReferenceEntry] = [
        ReferenceEntry(
            id: "linux-ubuntu-apt",
            title: "Ubuntu / Debian APT Package Management",
            category: "Linux Distro",
            difficulty: "Beginner",
            summary: "Update package indexes, upgrade installed packages, and inspect security updates on Debian/Ubuntu.",
            syntax: "sudo apt update && sudo apt upgrade -y",
            examples: [
                "apt list --upgradable",
                "apt-cache policy openssh-server",
                "sudo apt install --no-install-recommends curl jq"
            ],
            securityNote: "Verify repository signatures in /etc/apt/sources.list.d/ before adding third-party PPAs.",
            isDestructive: false,
            tags: ["ubuntu", "debian", "apt", "packages"]
        ),
        ReferenceEntry(
            id: "linux-rhel-dnf",
            title: "RHEL / Fedora / Rocky / AlmaLinux DNF",
            category: "Linux Distro",
            difficulty: "Beginner",
            summary: "Manage RPM packages, security advisories, and module streams on Enterprise Linux.",
            syntax: "sudo dnf check-update && sudo dnf upgrade --security",
            examples: [
                "dnf updateinfo list security",
                "sudo dnf install -y fail2ban",
                "rpm -qa --last | head -n 20"
            ],
            securityNote: "Keep GPG signature verification enabled (`gpgcheck=1`) in /etc/dnf/dnf.conf.",
            isDestructive: false,
            tags: ["rhel", "fedora", "rocky", "almalinux", "dnf"]
        ),
        ReferenceEntry(
            id: "linux-arch-pacman",
            title: "Arch Linux Pacman",
            category: "Linux Distro",
            difficulty: "Intermediate",
            summary: "Synchronize package databases and perform full rolling system upgrades.",
            syntax: "sudo pacman -Syu",
            examples: [
                "pacman -Ss nmap",
                "pacman -Qi wireguard-tools",
                "paccache -rk2"
            ],
            securityNote: "Never run partial upgrades (`pacman -Sy <pkg>` without `-u`); always review PKGBUILDs from AUR.",
            isDestructive: false,
            tags: ["arch", "pacman"]
        ),
        ReferenceEntry(
            id: "linux-alpine-apk",
            title: "Alpine Linux APK",
            category: "Linux Distro",
            difficulty: "Beginner",
            summary: "Lightweight musl/BusyBox package management commonly used in minimal Docker containers.",
            syntax: "apk update && apk add --no-cache <package>",
            examples: [
                "apk info -vv",
                "apk audit"
            ],
            securityNote: "Use `--no-cache` in Dockerfiles to minimize image footprint and attack surface.",
            isDestructive: false,
            tags: ["alpine", "apk", "docker"]
        ),
        ReferenceEntry(
            id: "linux-proxmox",
            title: "Proxmox VE Cluster & VM Operations",
            category: "Linux Distro",
            difficulty: "Advanced",
            summary: "Manage QEMU/KVM virtual machines, LXC containers, and ZFS/LVM storage on Proxmox VE.",
            syntax: "qm list | pct list",
            examples: [
                "qm status 100",
                "vzdump 100 --mode snapshot --compress zstd",
                "pveversion -v"
            ],
            securityNote: "Restrict Proxmox Web UI (8006) to management VLAN/VPN and enable TOTP MFA.",
            isDestructive: false,
            tags: ["proxmox", "virtualization", "kvm", "lxc"]
        ),
        ReferenceEntry(
            id: "linux-systemd",
            title: "Systemd Service & Journald Troubleshooting",
            category: "Linux Topic",
            difficulty: "Intermediate",
            summary: "Inspect unit states, reload unit files, and filter structured kernel/service logs.",
            syntax: "systemctl status <unit> && journalctl -u <unit> -n 100 --no-pager",
            examples: [
                "systemctl list-units --failed",
                "systemd-analyze security ssh.service",
                "journalctl -p err -b"
            ],
            securityNote: "Use `systemd-analyze security` to audit service sandboxing (ProtectSystem, NoNewPrivileges).",
            isDestructive: false,
            tags: ["systemd", "journalctl", "logs"]
        ),
        ReferenceEntry(
            id: "linux-lvm-dd-warning",
            title: "Block Device & Filesystem Wipe / Resize",
            category: "Linux Topic",
            difficulty: "Advanced",
            summary: "Low-level disk partitioning, LVM volume management, and raw block imaging.",
            syntax: "lsblk -f && pvs && vgs && lvs",
            examples: [
                "lsblk -o NAME,SIZE,FSTYPE,MOUNTPOINT",
                "sudo lvextend -r -L +10G /dev/vg0/lv_data"
            ],
            securityNote: "RISK WARNING: Commands like `dd`, `mkfs`, or `lvremove` permanently destroy data if pointed at the wrong block device. Always verify target with `lsblk` first.",
            isDestructive: true,
            tags: ["storage", "lvm", "filesystem", "destructive"]
        ),
        ReferenceEntry(
            id: "lang-swift",
            title: "Swift 6 Concurrency & CryptoKit",
            category: "Language",
            difficulty: "Intermediate",
            summary: "Structured concurrency with async/await, actors, Sendable, and Apple CryptoKit AEAD.",
            syntax: "let sealed = try AES.GCM.seal(data, using: key)",
            examples: [
                "await withTaskGroup(of: Result.self) { group in ... }",
                "SHA256.hash(data: payload)"
            ],
            securityNote: "Always mark cross-actor shared models `Sendable` and store symmetric keys in Keychain.",
            isDestructive: false,
            tags: ["swift", "ios", "concurrency", "cryptokit"]
        ),
        ReferenceEntry(
            id: "lang-kotlin",
            title: "Kotlin Coroutines, Flow & Jetpack Compose",
            category: "Language",
            difficulty: "Intermediate",
            summary: "Reactive state streams with StateFlow and declarative Material 3 UI.",
            syntax: "val uiState: StateFlow<UiState> = _state.asStateFlow()",
            examples: [
                "viewModelScope.launch(Dispatchers.IO) { repository.sync() }",
                "LaunchedEffect(key1) { ... }"
            ],
            securityNote: "Wrap cryptographic keys in AndroidKeyStore and avoid logging sensitive Flow emissions.",
            isDestructive: false,
            tags: ["kotlin", "android", "compose", "coroutines"]
        ),
        ReferenceEntry(
            id: "lang-python-fastapi",
            title: "Python & FastAPI Async Backend",
            category: "Framework",
            difficulty: "Intermediate",
            summary: "Type-safe Pydantic v2 request validation and async REST endpoints.",
            syntax: "@app.post('/api/v1/sync/push', response_model=SyncAck)",
            examples: [
                "uvicorn app.main:app --host 0.0.0.0 --port 8000",
                "pytest -v"
            ],
            securityNote: "Never pass untrusted user input to `subprocess(..., shell=True)` or `eval()`.",
            isDestructive: false,
            tags: ["python", "fastapi", "backend"]
        ),
        ReferenceEntry(
            id: "lang-rust-go",
            title: "Go & Rust Systems / Security Tooling",
            category: "Language",
            difficulty: "Advanced",
            summary: "Memory-safe systems programming and concurrent network/CLI services.",
            syntax: "cargo test --release | go test ./...",
            examples: [
                "go build -trimpath -ldflags='-s -w' ./cmd/agent",
                "cargo audit"
            ],
            securityNote: "Run `govulncheck` and `cargo audit` in CI to detect vulnerable dependencies.",
            isDestructive: false,
            tags: ["go", "rust", "security"]
        )
    ]
}
