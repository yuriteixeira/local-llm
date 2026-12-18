#!/usr/bin/env bash
# Wait until the NVIDIA driver is ready and upstream llama.cpp lists the
# expected CUDA devices.
set -euo pipefail

ENGINE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd -- "$ENGINE_DIR/../.." && pwd)"

# Locally built binaries keep their libraries beside them; the RUNPATH baked
# into an old build may still name the pre-rename source path.
export LD_LIBRARY_PATH="$ENGINE_DIR/src/build/bin${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"

exec bash "$ROOT_DIR/scripts/wait-for-devices.sh" \
  "${INFER_EXPECTED_DEVICES:-${INFER_DEVICE:-CUDA0,CUDA1}}" -- \
  "$ENGINE_DIR/src/build/bin/llama-server" --list-devices