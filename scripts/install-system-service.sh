#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: scripts/install-system-service.sh [options]

Install the inference-server systemd template and create the instance environment file.

Options:
  --user <name>         Linux user/group to run the service as (default: $SUDO_USER or $USER)
  --instance <name>     Systemd template instance name (default: same as --user)
  --engine <name>       Inference engine: llama-cpp or basalt (default: llama-cpp)
  --host <host>         Bind host (default: 0.0.0.0)
  --port <port>         Bind port (default: 8080)
  --device <device>     Legacy single CUDA readiness probe selector (default: CUDA1)
  --expected-devices <csv> Device strings required by the readiness probe (default: engine default)
  --model-presets <path> Model presets path passed to the engine (default: engine default)
  --models-max <n>      Maximum number of loaded models (default: 1)
  --parallel <n>        Parallel requests/sequences, llama.cpp engines only (default: 1)
  --workdir <path>      Repository/service working directory (default: repo root)
  --bin <path>          Engine server binary path (default: engine default)
  --no-start            Install files and reload systemd, but do not enable/start services
  -h, --help            Show this help
USAGE
}

fail() {
  echo "error: $*" >&2
  exit 1
}

repo_dir() {
  cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd
}

require_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "error: required command not found: $1" >&2
    exit 1
  fi
}

write_env_file() {
  local target=$1
  local tmp_file
  tmp_file=$(mktemp)
  trap 'rm -f "$tmp_file"' RETURN

  cat >"$tmp_file" <<EOF
INFER_WORKDIR=${INFER_WORKDIR}
INFER_ENGINE=${INFER_ENGINE}
INFER_BIN=${INFER_BIN}
INFER_HOST=${INFER_HOST}
INFER_PORT=${INFER_PORT}
INFER_MODEL_PRESET=${INFER_MODEL_PRESET}
INFER_MODELS_MAX=${INFER_MODELS_MAX}
INFER_PARALLEL=${INFER_PARALLEL}
INFER_DEVICE=${INFER_DEVICE}
INFER_EXPECTED_DEVICES=${INFER_EXPECTED_DEVICES}
INFER_CUDA_PROBE_ATTEMPTS=120
INFER_NVIDIA_SMI_TIMEOUT=5
INFER_LIST_DEVICES_TIMEOUT=10
INFER_CUDA_PROBE_SLEEP=2
EOF

  sudo install -d -m 0755 /etc/inference-server
  sudo install -m 0644 "$tmp_file" "$target"
}

install_basalt_cache_override() (
  local user=$1 home=$2 target=$3 cache_dir tmp_file
  cache_dir="${home%/}/.cache/basalt"
  # The path goes into a systemd directive. Reject special syntax and avoid
  # granting write access to another directory through a symlink.
  [[ "$home" = /* && "$cache_dir" =~ ^/[a-zA-Z0-9._/-]+$ ]] ||
    fail "unsupported Basalt cache path: $cache_dir"
  [[ "$(realpath -m -- "$cache_dir")" = "$(realpath -e -- "$home")/.cache/basalt" ]] ||
    fail "Basalt cache directory must be under the service user's home: $cache_dir"
  sudo -u "$user" mkdir -p -- "$cache_dir"

  tmp_file=$(mktemp)
  trap 'rm -f -- "$tmp_file"' EXIT
  printf '[Service]\nReadWritePaths=%s\n' "$cache_dir" > "$tmp_file"
  sudo install -D -m 0644 -- "$tmp_file" "$target"
)

REPO_DIR=$(repo_dir)
ROOT_DIR="$REPO_DIR"
SERVICE_USER=${SUDO_USER:-${USER}}
INSTANCE=""
ENGINE="llama-cpp"
INFER_WORKDIR="$REPO_DIR"
INFER_BIN=""
INFER_HOST="0.0.0.0"
INFER_PORT="8080"
INFER_DEVICE="CUDA1"
INFER_MODEL_PRESET=""
INFER_MODELS_MAX="1"
INFER_PARALLEL="1"
EXPECTED_DEVICES_SET=0
START_SERVICES=1

while [[ $# -gt 0 ]]; do
  case "$1" in
    --user)
      SERVICE_USER=${2:?missing value for --user}
      shift 2
      ;;
    --instance)
      INSTANCE=${2:?missing value for --instance}
      shift 2
      ;;
    --engine)
      ENGINE=${2:?missing value for --engine}
      shift 2
      ;;
    --host)
      INFER_HOST=${2:?missing value for --host}
      shift 2
      ;;
    --port)
      INFER_PORT=${2:?missing value for --port}
      shift 2
      ;;
    --device)
      INFER_DEVICE=${2:?missing value for --device}
      shift 2
      ;;
    --expected-devices)
      INFER_EXPECTED_DEVICES=${2:?missing value for --expected-devices}
      EXPECTED_DEVICES_SET=1
      shift 2
      ;;
    --model-presets)
      INFER_MODEL_PRESET=${2:?missing value for --model-presets}
      shift 2
      ;;
    --models-max)
      INFER_MODELS_MAX=${2:?missing value for --models-max}
      shift 2
      ;;
    --parallel)
      INFER_PARALLEL=${2:?missing value for --parallel}
      shift 2
      ;;
    --workdir)
      INFER_WORKDIR=${2:?missing value for --workdir}
      shift 2
      ;;
    --bin)
      INFER_BIN=${2:?missing value for --bin}
      shift 2
      ;;
    --no-start)
      START_SERVICES=0
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "error: unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

source "$REPO_DIR/scripts/engine-source.sh" "$ENGINE"

INSTANCE=${INSTANCE:-$SERVICE_USER}
INFER_ENGINE="$ENGINE"
INFER_BIN=${INFER_BIN:-$SERVER_BIN}
INFER_MODEL_PRESET=${INFER_MODEL_PRESET:-$DEFAULT_PRESET}
if [[ "$EXPECTED_DEVICES_SET" -eq 0 ]]; then
  INFER_EXPECTED_DEVICES="$DEFAULT_EXPECTED_DEVICES"
fi
SERVICE_NAME="inference-server@${INSTANCE}.service"
ENV_FILE="/etc/inference-server/${INSTANCE}.env"
UNIT_SOURCE="$REPO_DIR/inference-server@.service"

require_command sudo

if ! USER_ENTRY=$(getent passwd "$SERVICE_USER"); then
  fail "user does not exist: $SERVICE_USER"
fi
IFS=: read -r _ _ _ _ _ SERVICE_HOME _ <<< "$USER_ENTRY"

if ! getent group "$SERVICE_USER" >/dev/null; then
  echo "error: group does not exist: $SERVICE_USER" >&2
  echo "       the template uses Group=%i, so --instance must match an existing group" >&2
  exit 1
fi

if [[ "$INSTANCE" != "$SERVICE_USER" ]]; then
  echo "error: instance must match --user for the template User=%i/Group=%i design" >&2
  echo "       got instance=$INSTANCE user=$SERVICE_USER" >&2
  exit 1
fi

if [[ ! -f "$UNIT_SOURCE" ]]; then
  echo "error: missing systemd template: $UNIT_SOURCE" >&2
  exit 1
fi

if [[ ! -x "$RUN_SCRIPT" || ! -x "$PROBE_SCRIPT" ]]; then
  echo "error: engine scripts must be executable: $RUN_SCRIPT, $PROBE_SCRIPT" >&2
  exit 1
fi

if [[ ! -x "$INFER_BIN" ]]; then
  echo "error: engine binary is not executable: $INFER_BIN (build the engine first)" >&2
  exit 1
fi

if [[ "$INFER_MODEL_PRESET" = /* ]]; then
  PRESET_PATH="$INFER_MODEL_PRESET"
else
  PRESET_PATH="$INFER_WORKDIR/$INFER_MODEL_PRESET"
fi

if [[ ! -f "$PRESET_PATH" ]]; then
  echo "error: missing model presets file: $PRESET_PATH" >&2
  exit 1
fi

write_env_file "$ENV_FILE"
sudo cp "$UNIT_SOURCE" /etc/systemd/system/inference-server@.service
CACHE_OVERRIDE="/etc/systemd/system/$SERVICE_NAME.d/10-basalt-cache.conf"
if [[ "$ENGINE" = basalt ]]; then
  install_basalt_cache_override "$SERVICE_USER" "$SERVICE_HOME" "$CACHE_OVERRIDE"
elif [[ -f "$CACHE_OVERRIDE" ]]; then
  sudo rm -- "$CACHE_OVERRIDE"
fi
sudo systemctl daemon-reload

if [[ "$START_SERVICES" -eq 1 ]]; then
  sudo systemctl enable --now nvidia-persistenced.service
  sudo systemctl enable --now "$SERVICE_NAME"
fi

cat <<EOF
Installed $SERVICE_NAME

Engine:            $ENGINE
Environment file:  $ENV_FILE
Template unit:     /etc/systemd/system/inference-server@.service

Validation commands:
  systemctl status nvidia-persistenced "$SERVICE_NAME" --no-pager -l
  journalctl -u "$SERVICE_NAME" -f
  curl -4 -I "http://127.0.0.1:${INFER_PORT}/"
EOF