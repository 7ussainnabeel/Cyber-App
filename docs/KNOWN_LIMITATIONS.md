# Known Platform & Technical Limitations

1. **iOS & Android Sandbox Restrictions**:
   - **VeraCrypt Volumes**: Mounting block-device/FUSE VeraCrypt containers is not possible inside standard iOS or unrooted Android app sandboxes. Native mobile encryption uses CryptoKit/JCA AES-256-GCM and `age`-compatible formats.
   - **Raw Packet Capture (Suricata / Zeek)**: Unrooted iOS and Android devices cannot put Wi-Fi interfaces into promiscuous/monitor mode or capture arbitrary LAN traffic. Suricata and Zeek run in the Linux Docker backend (`network_mode: host`, `CAP_NET_RAW`, `CAP_NET_ADMIN`).
   - **Active Nmap SYN / OS Fingerprinting**: Raw socket crafting is blocked on mobile; local mobile network probes use standard TCP `connect()` checks, while full Nmap/Nuclei/ZAP/Greenbone scans run on the authorized Linux backend.
2. **NFC & BLE Platform Differences**:
   - **iOS Core NFC**: Restricted to NDEF read/write and specific ISO7816/FeliCa/ISO15693 entitlements; arbitrary UID emulation, payment card cloning, and background NFC tag reading without system sheet are unsupported by Apple.
   - **Android HCE**: Host Card Emulation is limited to ISO-DEP AID routing; arbitrary UID emulation and hardware secure-element bypass are impossible without root and explicitly excluded.
   - **Background BLE Mesh (BitChat)**: iOS severely throttles background BLE advertising/scanning and strips service UUIDs into overflow area; Android requires `BLUETOOTH_SCAN`/`BLUETOOTH_ADVERTISE`/`BLUETOOTH_CONNECT` runtime permissions and battery optimization exemptions for reliable background mesh.
3. **Mobile Security Analysis (MobSF)**:
   - An iPhone cannot dynamically execute or instrument Android APKs. Full decompilation and dynamic analysis run in the MobSF Docker container.
4. **Heavy Server Workloads**:
   - Wazuh, Greenbone, OpenProject, Nextcloud, Authentik, Ollama, and Qdrant are server-side workloads deployed via Docker Compose profiles on x86_64/arm64 Linux hosts (Raspberry Pi is suitable only for lightweight Core, Pi-hole, Headscale, Vaultwarden, and 2FAuth profiles).
