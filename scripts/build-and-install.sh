#!/usr/bin/env bash
set -euo pipefail

# Build Android APK & iOS IPA for apps/mobile and launch modern Impactor (not Cydia Impactor)
# to sideload the IPA onto an iOS device, plus optional adb install for Android.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
MOBILE_DIR="${ROOT_DIR}/apps/mobile"
DIST_DIR="${ROOT_DIR}/dist/mobile"
APK_OUT="${DIST_DIR}/unified-platform.apk"
IPA_OUT="${DIST_DIR}/unified-platform.ipa"

BUILD_APK=true
BUILD_IPA=true
LAUNCH_INSTALL=true

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Options:
  --apk-only     Build only the Android APK
  --ipa-only     Build only the iOS IPA
  --no-install   Build artifacts without launching Impactor or adb install
  -h, --help     Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --apk-only)   BUILD_IPA=false; shift ;;
    --ipa-only)   BUILD_APK=false; shift ;;
    --no-install) LAUNCH_INSTALL=false; shift ;;
    -h|--help)    usage; exit 0 ;;
    *)            echo "[ERROR] Unknown option: $1" >&2; usage; exit 1 ;;
  esac
done

log_info()  { printf '[INFO]  %s\n' "$*"; }
log_warn()  { printf '[WARN]  %s\n' "$*" >&2; }
log_error() { printf '[ERROR] %s\n' "$*" >&2; }

require_flutter() {
  if ! command -v flutter >/dev/null 2>&1; then
    log_error "Flutter SDK ('flutter') not found in PATH."
    log_error "Install Flutter first (e.g., https://docs.flutter.dev/get-started/install/macos) and re-run."
    exit 1
  fi
}

ensure_platform_dirs() {
  cd "$MOBILE_DIR"
  local missing=()
  if [[ "$BUILD_APK" == true && ! -d "${MOBILE_DIR}/android" ]]; then
    missing+=("android")
  fi
  if [[ "$BUILD_IPA" == true && ! -d "${MOBILE_DIR}/ios" ]]; then
    missing+=("ios")
  fi
  if [[ ${#missing[@]} -gt 0 ]]; then
    local platforms
    platforms="$(IFS=,; echo "${missing[*]}")"
    log_info "Generating missing Flutter platform directories (${platforms})..."
    flutter create . --platforms="$platforms"
  fi
  log_info "Fetching Flutter dependencies..."
  flutter pub get
}

build_apk() {
  cd "$MOBILE_DIR"
  log_info "Building Android release APK..."
  flutter build apk --release
  local built_apk="${MOBILE_DIR}/build/app/outputs/flutter-apk/app-release.apk"
  if [[ ! -f "$built_apk" ]]; then
    log_error "Expected APK not found at $built_apk"
    exit 1
  fi
  mkdir -p "$DIST_DIR"
  cp "$built_apk" "$APK_OUT"
  log_info "APK ready: $APK_OUT"
}

build_ipa() {
  if [[ "$(uname -s)" != "Darwin" ]]; then
    log_error "Building an iOS IPA requires macOS with Xcode."
    exit 1
  fi
  if ! command -v xcodebuild >/dev/null 2>&1; then
    log_error "Xcode (xcodebuild) is required to build the iOS IPA."
    exit 1
  fi

  cd "$MOBILE_DIR"
  mkdir -p "$DIST_DIR"

  log_info "Attempting signed/export IPA build..."
  if flutter build ipa --release; then
    local built_ipa
    built_ipa="$(find "${MOBILE_DIR}/build/ios/ipa" -maxdepth 1 -name '*.ipa' | head -n 1 || true)"
    if [[ -n "$built_ipa" && -f "$built_ipa" ]]; then
      cp "$built_ipa" "$IPA_OUT"
      log_info "Signed IPA ready: $IPA_OUT"
      return 0
    fi
  fi

  log_warn "Signed 'flutter build ipa' did not produce an IPA (no export/signing profile). Building unsigned IPA for Impactor..."
  flutter build ios --release --no-codesign
  local runner_app="${MOBILE_DIR}/build/ios/iphoneos/Runner.app"
  if [[ ! -d "$runner_app" ]]; then
    log_error "Expected Runner.app not found at $runner_app"
    exit 1
  fi

  local stage_dir
  stage_dir="$(mktemp -d)"
  trap 'rm -rf "$stage_dir"' RETURN
  mkdir -p "${stage_dir}/Payload"
  cp -R "$runner_app" "${stage_dir}/Payload/"
  (cd "$stage_dir" && zip -qry "$IPA_OUT" Payload)
  log_info "Unsigned IPA ready for Impactor signing: $IPA_OUT"
}

install_apk_if_connected() {
  if ! command -v adb >/dev/null 2>&1; then
    log_warn "adb not found; skipping automatic Android APK install."
    return 0
  fi
  local connected
  connected="$(adb devices | awk 'NR>1 && $2=="device" {print $1}')"
  if [[ -z "$connected" ]]; then
    log_warn "No authorized Android device connected via adb. Connect a device and run: adb install -r \"$APK_OUT\""
    return 0
  fi
  log_info "Installing APK onto connected Android device(s)..."
  adb install -r "$APK_OUT"
}

find_modern_impactor() {
  # Explicitly look for modern Impactor / PlumeImpactor (not legacy Cydia Impactor).
  local candidates=(
    "/Applications/Impactor.app"
    "${HOME}/Applications/Impactor.app"
    "/Applications/PlumeImpactor.app"
    "${HOME}/Applications/PlumeImpactor.app"
  )
  for app in "${candidates[@]}"; do
    if [[ -d "$app" ]]; then
      echo "$app"
      return 0
    fi
  done
  if command -v impactor >/dev/null 2>&1; then
    echo "CLI:$(command -v impactor)"
    return 0
  fi
  if command -v plumeimpactor >/dev/null 2>&1; then
    echo "CLI:$(command -v plumeimpactor)"
    return 0
  fi
  return 1
}

launch_impactor() {
  local found
  if ! found="$(find_modern_impactor)"; then
    log_warn "Modern Impactor (Impactor.app / PlumeImpactor.app) was not found in /Applications or ~/Applications."
    log_warn "Install Impactor (not Cydia Impactor), then open \"$IPA_OUT\" with it to sideload onto your iOS device."
    return 0
  fi

  if [[ "$found" == CLI:* ]]; then
    local cli_bin="${found#CLI:}"
    log_info "Launching Impactor CLI ($cli_bin) with $IPA_OUT..."
    "$cli_bin" "$IPA_OUT"
  else
    log_info "Launching $found with $IPA_OUT..."
    open -a "$found" "$IPA_OUT"
  fi
}

main() {
  require_flutter
  ensure_platform_dirs

  if [[ "$BUILD_APK" == true ]]; then
    build_apk
    if [[ "$LAUNCH_INSTALL" == true ]]; then
      install_apk_if_connected
    fi
  fi

  if [[ "$BUILD_IPA" == true ]]; then
    build_ipa
    if [[ "$LAUNCH_INSTALL" == true ]]; then
      launch_impactor
    fi
  fi
}

main
