#!/usr/bin/env bash
# Wait until the NVIDIA driver is ready and basalt enumerates the GPUs.
# Basalt numbers devices the way CUDA_VISIBLE_DEVICES does ("device 0",
# "device 1"), not with CUDA names. Set INFER_EXPECTED_DEVICES (for example
# "device 1") to require a specific card; the default only requires that
# basalt-device can list devices at all.
set -euo pipefail

ENGINE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd -- "$ENGINE_DIR/../.." && pwd)"

exec bash "$ROOT_DIR/scripts/wait-for-devices.sh" \
  "${INFER_EXPECTED_DEVICES:-}" -- \
  "$ENGINE_DIR/src/bin/basalt-device" --list-devices