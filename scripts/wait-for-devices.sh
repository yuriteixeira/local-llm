#!/usr/bin/env bash
# Wait until nvidia-smi works and an engine device list command reports the
# expected devices. Shared by the per engine probe scripts.
#
# Usage: wait-for-devices.sh <expected-devices-csv> -- <command> [arguments...]
#
# The expected devices are a comma separated list of strings to look for in
# the command output; spaces inside one entry are kept. An empty list accepts
# any successful device list. Probe timing comes from INFER_CUDA_PROBE_ATTEMPTS,
# INFER_NVIDIA_SMI_TIMEOUT, INFER_LIST_DEVICES_TIMEOUT and INFER_CUDA_PROBE_SLEEP.
set -euo pipefail

[[ $# -ge 3 && "${2:-}" = "--" ]] || {
  echo "usage: wait-for-devices.sh <expected-devices-csv> -- <command> [arguments...]" >&2
  exit 1
}
expected="$1"
shift 2
[[ $# -gt 0 ]] || { echo "error: missing probe command" >&2; exit 1; }

attempts="${INFER_CUDA_PROBE_ATTEMPTS:-120}"
smi_timeout="${INFER_NVIDIA_SMI_TIMEOUT:-5}"
list_timeout="${INFER_LIST_DEVICES_TIMEOUT:-10}"
probe_sleep="${INFER_CUDA_PROBE_SLEEP:-2}"

probe_matches() {
  local devices ok dev
  timeout "$smi_timeout" nvidia-smi >/dev/null 2>&1 || return 1
  devices="$(timeout "$list_timeout" "$@" 2>/dev/null)" || return 1
  [[ -n "$expected" ]] || return 0
  ok=1
  local devs=()
  local IFS=','
  read -ra devs <<< "$expected"
  for dev in "${devs[@]}"; do
    printf '%s\n' "$devices" | grep -qF -- "$dev" || ok=0
  done
  [[ "$ok" -eq 1 ]]
}

for ((attempt = 1; attempt <= attempts; attempt++)); do
  if probe_matches "$@"; then
    exit 0
  fi
  sleep "$probe_sleep"
done

echo "error: device readiness probe failed: $*" >&2
exit 1