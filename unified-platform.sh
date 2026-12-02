#!/usr/bin/env bash
set -euo pipefail

# Unified Platform — Installation & Management Controller
# Supports: install, start, stop, restart, status, logs, update, backup, restore, uninstall, doctor

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMPOSE_DIR="${SCRIPT_DIR}/infrastructure/docker"
CORE_COMPOSE="${COMPOSE_DIR}/docker-compose.core.yml"
ENV_FILE="${COMPOSE_DIR}/.env"
ENV_EXAMPLE="${COMPOSE_DIR}/.env.example"
BACKUP_DIR="${SCRIPT_DIR}/deployment/backups"
BRANDING_FILE="${SCRIPT_DIR}/core/configuration/branding.json"

log_info()  { printf '[INFO]  %s\n' "$*"; }
log_warn()  { printf '[WARN]  %s\n' "$*" >&2; }
log_error() { printf '[ERROR] %s\n' "$*" >&2; }

detect_os() {
  OS_NAME="$(uname -s)"
  ARCH_NAME="$(uname -m)"
  DISTRO="unknown"
  IS_RPI="false"

  if [[ "$OS_NAME" == "Linux" ]]; then
    if [[ -f /etc/os-release ]]; then
      # shellcheck disable=SC1091
      source /etc/os-release
      DISTRO="${ID:-unknown} ${VERSION_ID:-}"
    fi
    if [[ -f /proc/device-tree/model ]] && grep -qi "raspberry pi" /proc/device-tree/model 2>/dev/null; then
      IS_RPI="true"
    fi
  elif [[ "$OS_NAME" == "Darwin" ]]; then
    DISTRO="macOS $(sw_vers -productVersion 2>/dev/null || echo '')"
  fi
}

detect_resources() {
  CPU_CORES="unknown"
  RAM_MB="unknown"
  DISK_FREE="unknown"

  if command -v nproc >/dev/null 2>&1; then
    CPU_CORES="$(nproc)"
  elif command -v sysctl >/dev/null 2>&1; then
    CPU_CORES="$(sysctl -n hw.ncpu 2>/dev/null || echo 'unknown')"
  fi

  if [[ -f /proc/meminfo ]]; then
    RAM_KB="$(awk '/MemTotal/ {print $2}' /proc/meminfo)"
    RAM_MB="$((RAM_KB / 1024))"
  elif command -v sysctl >/dev/null 2>&1; then
    RAM_BYTES="$(sysctl -n hw.memsize 2>/dev/null || echo 0)"
    if [[ "$RAM_BYTES" -gt 0 ]]; then
      RAM_MB="$((RAM_BYTES / 1024 / 1024))"
    fi
  fi

  DISK_FREE="$(df -h "$SCRIPT_DIR" | awk 'NR==2 {print $4}')"
}

detect_docker() {
  DOCKER_BIN=""
  COMPOSE_CMD=""
  if command -v docker >/dev/null 2>&1; then
    DOCKER_BIN="$(command -v docker)"
    if docker compose version >/dev/null 2>&1; then
      COMPOSE_CMD="docker compose"
    elif command -v docker-compose >/dev/null 2>&1; then
      COMPOSE_CMD="docker-compose"
    fi
  fi
}

generate_secret() {
  if command -v openssl >/dev/null 2>&1; then
    openssl rand -hex 24
  else
    LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c 32
  fi
}

ensure_env() {
  if [[ ! -f "$ENV_FILE" ]]; then
    if [[ ! -f "$ENV_EXAMPLE" ]]; then
      log_error "Missing $ENV_EXAMPLE"
      exit 1
    fi
    log_info "Creating $ENV_FILE with generated secrets..."
    cp "$ENV_EXAMPLE" "$ENV_FILE"
    local pg_pass redis_pass jwt_secret
    pg_pass="$(generate_secret)"
    redis_pass="$(generate_secret)"
    jwt_secret="$(generate_secret)"
    if [[ "$OS_NAME" == "Darwin" ]]; then
      sed -i '' "s|CHANGE_ME_STRONG_PASSWORD|${pg_pass}|g" "$ENV_FILE"
      sed -i '' "s|CHANGE_ME_REDIS_PASSWORD|${redis_pass}|g" "$ENV_FILE"
      sed -i '' "s|CHANGE_ME_JWT_SECRET|${jwt_secret}|g" "$ENV_FILE"
    else
      sed -i "s|CHANGE_ME_STRONG_PASSWORD|${pg_pass}|g" "$ENV_FILE"
      sed -i "s|CHANGE_ME_REDIS_PASSWORD|${redis_pass}|g" "$ENV_FILE"
      sed -i "s|CHANGE_ME_JWT_SECRET|${jwt_secret}|g" "$ENV_FILE"
    fi
    chmod 600 "$ENV_FILE"
    log_info "Generated $ENV_FILE (permissions 600)."
  fi
}

require_compose() {
  detect_docker
  if [[ -z "$DOCKER_BIN" ]] || [[ -z "$COMPOSE_CMD" ]]; then
    log_error "Docker and Docker Compose are required. Run './unified-platform.sh doctor' for details."
    exit 1
  fi
}

cmd_doctor() {
  detect_os
  detect_resources
  detect_docker
  echo "=== Unified Platform Doctor ==="
  echo "OS / Distro   : $OS_NAME ($DISTRO)"
  echo "Architecture  : $ARCH_NAME"
  echo "Raspberry Pi  : $IS_RPI"
  echo "CPU Cores     : $CPU_CORES"
  echo "RAM (MB)      : $RAM_MB"
  echo "Free Disk     : $DISK_FREE"
  echo "Docker        : ${DOCKER_BIN:-NOT FOUND}"
  echo "Compose       : ${COMPOSE_CMD:-NOT FOUND}"
  echo "Env File      : $([[ -f "$ENV_FILE" ]] && echo "present" || echo "not initialized")"
  echo "Branding File : $([[ -f "$BRANDING_FILE" ]] && echo "present" || echo "missing")"
}

compose_args() {
  local profile="${PROFILE:-core}"
  local args=("-f" "$CORE_COMPOSE")
  if [[ "$profile" == "all" ]]; then
    for p in ai vault security it-ops knowledge comms; do
      local f="${COMPOSE_DIR}/docker-compose.${p}.yml"
      [[ -f "$f" ]] && args+=("-f" "$f")
    done
  elif [[ "$profile" != "core" ]]; then
    local f="${COMPOSE_DIR}/docker-compose.${profile}.yml"
    if [[ ! -f "$f" ]]; then
      log_error "Unknown profile: $profile"
      exit 1
    fi
    args+=("-f" "$f")
  fi
  args+=("--env-file" "$ENV_FILE")
  printf '%s\n' "${args[@]}"
}

run_compose() {
  local args=()
  while IFS= read -r line; do
    args+=("$line")
  done < <(compose_args)
  $COMPOSE_CMD "${args[@]}" "$@"
}

cmd_install() {
  detect_os
  detect_resources
  require_compose
  ensure_env
  log_info "Starting profile: ${PROFILE:-core}..."
  run_compose up -d --build
  log_info "Platform (${PROFILE:-core}) installed and started."
}

cmd_start() {
  require_compose
  ensure_env
  run_compose up -d
}

cmd_standalone() {
  if ! command -v node >/dev/null 2>&1; then
    log_error "Node.js is required for standalone mode."
    exit 1
  fi
  log_info "Starting Unified Platform in standalone mode (http://localhost:${PORT:-3000})..."
  UNIFIED_STANDALONE=true exec node "${SCRIPT_DIR}/core/backend/src/server.js"
}

cmd_stop() {
  require_compose
  $COMPOSE_CMD -f "$CORE_COMPOSE" --env-file "$ENV_FILE" stop
}

cmd_restart() {
  require_compose
  $COMPOSE_CMD -f "$CORE_COMPOSE" --env-file "$ENV_FILE" restart
}

cmd_status() {
  require_compose
  $COMPOSE_CMD -f "$CORE_COMPOSE" --env-file "$ENV_FILE" ps
}

cmd_logs() {
  require_compose
  $COMPOSE_CMD -f "$CORE_COMPOSE" --env-file "$ENV_FILE" logs --tail=100 -f
}

cmd_update() {
  require_compose
  log_info "Pulling pinned images and restarting services..."
  $COMPOSE_CMD -f "$CORE_COMPOSE" --env-file "$ENV_FILE" pull
  $COMPOSE_CMD -f "$CORE_COMPOSE" --env-file "$ENV_FILE" up -d
}

cmd_backup() {
  mkdir -p "$BACKUP_DIR"
  local ts archive
  ts="$(date +%Y%m%d_%H%M%S)"
  archive="${BACKUP_DIR}/unified_backup_${ts}.tar.gz"
  log_info "Creating configuration and manifest backup at $archive..."
  tar -czf "$archive" \
    -C "$SCRIPT_DIR" \
    core/configuration \
    docs/repository-manifest.md \
    licenses/license-inventory.md \
    $( [[ -f "$ENV_FILE" ]] && echo "infrastructure/docker/.env" || true )
  log_info "Backup created: $archive"
}

cmd_restore() {
  local archive="${1:-}"
  if [[ -z "$archive" ]] || [[ ! -f "$archive" ]]; then
    log_error "Usage: $0 restore <path-to-backup.tar.gz>"
    exit 1
  fi
  read -r -p "Restore configuration from $archive? This overwrites current config. [y/N]: " confirm
  if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
    log_info "Restore cancelled."
    exit 0
  fi
  tar -xzf "$archive" -C "$SCRIPT_DIR"
  log_info "Restore completed."
}

cmd_uninstall() {
  require_compose
  read -r -p "Stop and remove containers? Volumes (user data) will be preserved. [y/N]: " confirm
  if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
    log_info "Uninstall cancelled."
    exit 0
  fi
  $COMPOSE_CMD -f "$CORE_COMPOSE" --env-file "$ENV_FILE" down
  log_info "Containers removed. Persistent volumes preserved."
}

interactive_menu() {
  while true; do
    echo ""
    echo "=== Unified Platform Controller ==="
    echo "1) Doctor (System & Dependency Check)"
    echo "2) Install (Core Profile)"
    echo "3) Start"
    echo "4) Stop"
    echo "5) Restart"
    echo "6) Status"
    echo "7) Logs"
    echo "8) Update"
    echo "9) Backup"
    echo "10) Uninstall (Preserves Data)"
    echo "0) Exit"
    read -r -p "Select an option: " choice
    case "$choice" in
      1) cmd_doctor ;;
      2) cmd_install ;;
      3) cmd_start ;;
      4) cmd_stop ;;
      5) cmd_restart ;;
      6) cmd_status ;;
      7) cmd_logs ;;
      8) cmd_update ;;
      9) cmd_backup ;;
      10) cmd_uninstall ;;
      0) exit 0 ;;
      *) log_warn "Invalid option: $choice" ;;
    esac
  done
}

main() {
  PROFILE="core"
  local positional=()
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --profile)
        PROFILE="${2:-core}"
        shift 2
        ;;
      *)
        positional+=("$1")
        shift
        ;;
    esac
  done
  local cmd="${positional[0]:-menu}"
  local rest=("${positional[@]:1}")
  case "$cmd" in
    doctor)     cmd_doctor ;;
    install)    cmd_install ;;
    start)      cmd_start ;;
    standalone) cmd_standalone ;;
    stop)       cmd_stop ;;
    restart)    cmd_restart ;;
    status)     cmd_status ;;
    logs)       cmd_logs ;;
    update)     cmd_update ;;
    backup)     cmd_backup ;;
    restore)    cmd_restore "${rest[@]}" ;;
    uninstall)  cmd_uninstall ;;
    menu)       interactive_menu ;;
    *)
      log_error "Unknown command: $cmd"
      echo "Usage: $0 [--profile core|ai|vault|security|it-ops|knowledge|comms|all] {install|start|standalone|stop|restart|status|logs|update|backup|restore|uninstall|doctor|menu}"
      exit 1
      ;;
  esac
}

main "$@"
