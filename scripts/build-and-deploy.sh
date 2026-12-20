#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="${ROOT_DIR}/dist"
mkdir -p "${DIST_DIR}"

# ------------------------------------------------------------------
# 1. Android Environment & APK Build
# ------------------------------------------------------------------
echo "=== [1/4] Building Android APK ==="
if [[ -z "${JAVA_HOME:-}" ]]; then
  if [[ -d "/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home" ]]; then
    export JAVA_HOME="/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home"
  elif [[ -d "/Applications/Android Studio.app/Contents/jbr/Contents/Home" ]]; then
    export JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
  fi
fi

if [[ -z "${ANDROID_HOME:-}" && -d "${HOME}/Library/Android/sdk" ]]; then
  export ANDROID_HOME="${HOME}/Library/Android/sdk"
fi

GRADLE_BIN="$(find "${HOME}/.gradle/wrapper/dists/gradle-8.11.1-bin" -name gradle -type f 2>/dev/null | head -n 1 || true)"
if [[ -z "${GRADLE_BIN}" ]]; then
  GRADLE_BIN="$(command -v gradle 2>/dev/null || true)"
fi
if [[ -z "${GRADLE_BIN}" ]]; then
  GRADLE_BIN="$(find "${HOME}/.gradle/wrapper/dists" -name gradle -type f 2>/dev/null | sort -V | tail -n 1 || true)"
fi

if [[ -z "${GRADLE_BIN}" ]]; then
  echo "ERROR: Gradle not found in PATH or ~/.gradle/wrapper/dists."
  exit 1
fi

"${GRADLE_BIN}" -p "${ROOT_DIR}/apps/android" assembleDebug --no-daemon
APK_SRC="${ROOT_DIR}/apps/android/app/build/outputs/apk/debug/app-debug.apk"
APK_OUT="${DIST_DIR}/AegisPlatform-debug.apk"
cp -f "${APK_SRC}" "${APK_OUT}"
echo "[OK] APK built: ${APK_OUT}"

# ------------------------------------------------------------------
# 2. Install APK on Connected Android Device
# ------------------------------------------------------------------
echo ""
echo "=== [2/4] Installing APK via ADB ==="
ADB_BIN="$(command -v adb 2>/dev/null || echo "${ANDROID_HOME:-}/platform-tools/adb")"
if [[ -x "${ADB_BIN}" ]]; then
  CONNECTED_DEVICES="$("${ADB_BIN}" devices | awk 'NR>1 && $2=="device" {print $1}')"
  if [[ -n "${CONNECTED_DEVICES}" ]]; then
    for dev in ${CONNECTED_DEVICES}; do
      echo "[ADB] Installing onto ${dev}..."
      "${ADB_BIN}" -s "${dev}" install -r "${APK_OUT}"
    done
    echo "[OK] APK installed."
  else
    echo "[WARN] No connected Android device found via adb. Skipping install (APK saved at ${APK_OUT})."
  fi
else
  echo "[WARN] adb not found. Skipping APK install (APK saved at ${APK_OUT})."
fi

# ------------------------------------------------------------------
# 3. Build iOS IPA (Unsigned Payload for Impactor)
# ------------------------------------------------------------------
echo ""
echo "=== [3/4] Building iOS IPA ==="
IOS_BUILD_DIR="/tmp/aegis-ios-build"
rm -rf "${IOS_BUILD_DIR}"
mkdir -p "${IOS_BUILD_DIR}/Payload"

xcodebuild \
  -project "${ROOT_DIR}/apps/ios/AegisPlatform.xcodeproj" \
  -scheme AegisPlatform \
  -configuration Release \
  -sdk iphoneos \
  -derivedDataPath "${IOS_BUILD_DIR}/DerivedData" \
  SYMROOT="${IOS_BUILD_DIR}/Products" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build

APP_PATH="${IOS_BUILD_DIR}/Products/Release-iphoneos/AegisPlatform.app"
if [[ ! -d "${APP_PATH}" ]]; then
  APP_PATH="$(find "${IOS_BUILD_DIR}" -name "AegisPlatform.app" -type d | head -n 1 || true)"
fi

if [[ -z "${APP_PATH}" || ! -d "${APP_PATH}" ]]; then
  echo "ERROR: AegisPlatform.app not found after xcodebuild."
  exit 1
fi

cp -R "${APP_PATH}" "${IOS_BUILD_DIR}/Payload/"
IPA_OUT="${DIST_DIR}/AegisPlatform.ipa"
rm -f "${IPA_OUT}"
(cd "${IOS_BUILD_DIR}" && zip -qry "${IPA_OUT}" Payload)
echo "[OK] IPA built: ${IPA_OUT}"

# ------------------------------------------------------------------
# 4. Open Impactor (not Cydia) to Upload IPA to Device
# ------------------------------------------------------------------
echo ""
echo "=== [4/4] Opening Impactor ==="
if [[ -d "/Applications/Impactor.app" ]]; then
  open -a "/Applications/Impactor.app" "${IPA_OUT}"
  echo "[OK] Opened /Applications/Impactor.app with ${IPA_OUT}."
elif [[ -d "${HOME}/Applications/Impactor.app" ]]; then
  open -a "${HOME}/Applications/Impactor.app" "${IPA_OUT}"
  echo "[OK] Opened ${HOME}/Applications/Impactor.app with ${IPA_OUT}."
else
  echo "[WARN] Impactor.app not found in /Applications. IPA is ready at: ${IPA_OUT}"
  open -R "${IPA_OUT}"
fi
