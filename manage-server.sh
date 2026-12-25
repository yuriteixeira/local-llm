#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: ./manage-server.sh [--instance <name>] <action> [installer options]

Actions:
  install      Install/update the systemd template service and env file
  download-models  Download and verify models from the selected preset
  update-build [engine] [ref]  Fetch the latest release (or ref) and compile it
  changelog [engine] [ref]  Summarize remote changes without updating or compiling
  enable       Enable the service at boot
  start        Start the service
  stop         Stop the service
  restart      Restart the service
  status       Show service status
  logs         Follow service logs
  snapshot     Print useful diagnostics for nvidia-persistenced and the service
  test-start   Run the cold-start validation script

Instance defaults to $INFER_SERVICE_INSTANCE or $USER.
Engines are llama-cpp and basalt; pass --engine <name> to "install" to pick one.
Installer options after "install" are forwarded to scripts/install-system-service.sh.
The download-models action uses PRESET and MAX_JOBS from the environment.
The update-build and changelog actions target the newest vX.Y.Z release tag by
default, or the engine default branch (llama-cpp: master, basalt: main) when
the remote has no such tag. A ref argument selects a branch or tag on the
remote.
update-build does not restart the service.
The changelog action uses pi -p and saves /tmp/engine-<engine>-summary-YYYY-MM-DD.md.
USAGE
}

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
INSTANCE="${INFER_SERVICE_INSTANCE:-${LLAMA_SERVICE_INSTANCE:-$USER}}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --instance)
      INSTANCE=${2:?missing value for --instance}
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      break
      ;;
  esac
done

ACTION=${1:-}
if [[ -z "$ACTION" ]]; then
  usage >&2
  exit 1
fi
shift || true

SERVICE_NAME="inference-server@${INSTANCE}.service"

case "$ACTION" in
  install)
    exec "$SCRIPT_DIR/scripts/install-system-service.sh" --instance "$INSTANCE" --user "$INSTANCE" "$@"
    ;;
  download-models)
    exec "$SCRIPT_DIR/scripts/download-preset-models.sh" "$@"
    ;;
  update-build)
    exec bash "$SCRIPT_DIR/scripts/update-build.sh" "$@"
    ;;
  changelog)
    exec bash "$SCRIPT_DIR/scripts/changelog.sh" "$@"
    ;;
  enable)
    sudo systemctl enable "$SERVICE_NAME"
    ;;
  start)
    sudo systemctl start "$SERVICE_NAME"
    ;;
  stop)
    sudo systemctl stop "$SERVICE_NAME"
    ;;
  restart)
    sudo systemctl restart "$SERVICE_NAME"
    ;;
  status)
    systemctl status nvidia-persistenced.service "$SERVICE_NAME" --no-pager -l
    ;;
  logs)
    journalctl -u "$SERVICE_NAME" -f
    ;;
  snapshot)
    echo "# systemd status"
    systemctl status nvidia-persistenced.service "$SERVICE_NAME" --no-pager -l || true
    echo
    echo "# recent service logs"
    journalctl -u "$SERVICE_NAME" -n 120 --no-pager || true
    echo
    echo "# environment file"
    if [[ -r "/etc/inference-server/${INSTANCE}.env" ]]; then
      sed 's/^/  /' "/etc/inference-server/${INSTANCE}.env"
    else
      echo "  /etc/inference-server/${INSTANCE}.env is not readable"
    fi
    ;;
  test-start)
    exec "$SCRIPT_DIR/scripts/test-service-start.sh" --instance "$INSTANCE" "$@"
    ;;
  *)
    echo "error: unknown action: $ACTION" >&2
    usage >&2
    exit 1
    ;;
esac