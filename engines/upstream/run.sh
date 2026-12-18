#!/usr/bin/env bash
# Start the upstream llama.cpp server with the INFER_* service environment.
set -euo pipefail

ENGINE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd -- "$ENGINE_DIR/../.." && pwd)"

exec bash "$ROOT_DIR/scripts/run-llama-cpp.sh" "$ENGINE_DIR"