#!/usr/bin/env bash
# Start the basalt server with the INFER_* service environment.
# Basalt reads its models from a JSON config (INFER_MODEL_PRESET) and takes
# the address, port and loaded model cap from these variables. Basalt only
# runs on NVIDIA Blackwell GPUs; per model GPU choice lives in the config.
set -euo pipefail

ENGINE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

exec "$ENGINE_DIR/src/bin/basalt" serve \
  --config "${INFER_MODEL_PRESET:-$ENGINE_DIR/../../model-presets.basalt.json}" \
  --host "${INFER_HOST:-0.0.0.0}" \
  --port "${INFER_PORT:-8080}" \
  --max-loaded-models "${INFER_MODELS_MAX:-1}"