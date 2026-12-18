#!/usr/bin/env bash
# Shared engine settings. The caller supplies fail() and ROOT_DIR.
# Sets ENGINE, BRANCH, ENGINE_DIR, SRC_DIR, REPO_URL, DEFAULT_BRANCH,
# BUILD_SCRIPT, SERVER_BIN, RUN_SCRIPT, PROBE_SCRIPT, DEFAULT_PRESET and
# DEFAULT_EXPECTED_DEVICES for the requested engine.
ENGINE="${1:-llama-cpp}"
[[ $# -le 2 ]] || fail 'expected optional engine and branch arguments'
case "$ENGINE" in
  llama-cpp)
    REPO_URL='https://github.com/ggml-org/llama.cpp.git'
    DEFAULT_BRANCH=master
    BUILD_SCRIPT="$ROOT_DIR/engines/llama-cpp/build.sh"
    SERVER_BIN="$ROOT_DIR/engines/llama-cpp/src/build/bin/llama-server"
    DEFAULT_PRESET="$ROOT_DIR/model-presets.llama-cpp.ini"
    DEFAULT_EXPECTED_DEVICES='CUDA0,CUDA1'
    ;;
  basalt)
    REPO_URL='git@github.com:jesdga95/basalt.git'
    DEFAULT_BRANCH=main
    BUILD_SCRIPT="$ROOT_DIR/engines/basalt/build.sh"
    SERVER_BIN="$ROOT_DIR/engines/basalt/src/bin/basalt"
    DEFAULT_PRESET="$ROOT_DIR/model-presets.basalt.json"
    # Basalt needs a Blackwell GPU and numbers devices the way
    # CUDA_VISIBLE_DEVICES does, so there is no CUDA name to require here.
    DEFAULT_EXPECTED_DEVICES=''
    ;;
  *) fail "unknown engine: $ENGINE (use llama-cpp or basalt)" ;;
esac
BRANCH="${2:-$DEFAULT_BRANCH}"
git check-ref-format "refs/heads/$BRANCH" >/dev/null || fail "invalid branch: $BRANCH"
[[ "$BRANCH" != -* ]] || fail "invalid branch: $BRANCH"
ENGINE_DIR="$ROOT_DIR/engines/$ENGINE"
SRC_DIR="$ENGINE_DIR/src"
RUN_SCRIPT="$ENGINE_DIR/run.sh"
PROBE_SCRIPT="$ENGINE_DIR/probe.sh"