# Android Application Build & Architecture Guide

## Technology Stack
- **Language / UI**: Kotlin 2.0, Jetpack Compose (Material 3), Coroutines & StateFlow.
- **Build System**: Gradle 8.11.1 Kotlin DSL (`apps/android/build.gradle.kts`, `apps/android/app/build.gradle.kts`).
- **Persistence**: Native `SQLiteOpenHelper` (`LocalDatabase.kt`) + isolated AES-256-GCM Password Vault (`IsolatedVaultStore`).
- **Networking**: OkHttp 4.12 (`ApiStudioEngine`).
- **Hardware**: Android NFC (`NfcAdapter`) & BLE (`BluetoothLeScanner`) without requiring root or Shizuku.

## Building & Testing
```bash
JAVA_HOME=/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home \
ANDROID_HOME=/Users/7ussain_nabeel/Library/Android/sdk \
gradle -p apps/android testDebugUnitTest assembleDebug
```
For release builds (`.apk` / `.aab`), configure a local `keystore.properties` outside git and run `assembleRelease` / `bundleRelease`. Never commit `.jks` or `.keystore` files.
