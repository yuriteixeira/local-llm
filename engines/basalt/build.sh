#!/usr/bin/env bash
set -euo pipefail

readonly ENGINE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
readonly SRC_DIR="$ENGINE_DIR/src"

if [[ ! -e "$SRC_DIR/CMakeLists.txt" ]]; then
  echo "error: missing basalt source: $SRC_DIR" >&2
  echo "       run: git submodule update --init engines/basalt/src" >&2
  exit 1
fi

# Build dependencies on Arch Linux. Basalt needs the CUDA 13 toolkit (nvcc),
# Ninja and GCC 13 or newer; uv is fetched by the build when missing.
sudo pacman -S --needed --noconfirm cmake ninja base-devel cuda

export PATH="/opt/cuda/bin:$PATH"

# A build cache generated from another source path (for example, before a
# directory rename) cannot be reconfigured; start from a clean build directory.
bash "$ENGINE_DIR/../../scripts/ensure-fresh-build-dir.sh" "$SRC_DIR" "$SRC_DIR/build"

# The release preset configures build/, builds bin/ for every model and runs
# uv sync for the server's Python environment (.venv).
cd "$SRC_DIR"
cmake --workflow --preset release

echo
echo "basalt source:     $SRC_DIR"
echo "server binary:     $SRC_DIR/bin/basalt"
echo "python env:        $SRC_DIR/.venv"