#!/usr/bin/env bash
# Start a llama.cpp based engine server. The caller passes the engine directory.
# The INFER_* service environment variables map to llama-server flags; engine
# specifics stay outside this shared script.
set -euo pipefail

ENGINE_DIR="${1:?usage: run-llama-cpp.sh <engine-dir>}"

# Locally built binaries keep their libraries beside them; the RUNPATH baked
# into an old build may still name the pre-rename source path.
export LD_LIBRARY_PATH="$ENGINE_DIR/src/build/bin${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"

exec "$ENGINE_DIR/src/build/bin/llama-server" \
  --host "${INFER_HOST:-0.0.0.0}" \
  --port "${INFER_PORT:-8080}" \
  --models-preset "${INFER_MODEL_PRESET:-$ENGINE_DIR/../../model-presets.llama-cpp.ini}" \
  --models-max "${INFER_MODELS_MAX:-1}" \
  --parallel "${INFER_PARALLEL:-1}" \
  --metrics \
  --ui-mcp-proxy