#!/usr/bin/env bash
# Shared engine settings. The caller supplies fail() and ROOT_DIR.
# Sets ENGINE, ENGINE_DIR, SRC_DIR, REPO_URL, DEFAULT_BRANCH,
# BUILD_SCRIPT, SERVER_BIN, RUN_SCRIPT, PROBE_SCRIPT, DEFAULT_PRESET and
# DEFAULT_EXPECTED_DEVICES for the requested engine. The caller invokes
# resolve_engine_ref [ref] to set REF and REF_KIND (tag or branch).
ENGINE="${1:-llama-cpp}"
[[ $# -le 2 ]] || fail 'expected optional engine and ref arguments'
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
ENGINE_DIR="$ROOT_DIR/engines/$ENGINE"
SRC_DIR="$ENGINE_DIR/src"
RUN_SCRIPT="$ENGINE_DIR/run.sh"
PROBE_SCRIPT="$ENGINE_DIR/probe.sh"

# resolve_engine_ref [ref]
# Without an argument, targets the newest vX.Y.Z tag on the remote, or
# DEFAULT_BRANCH with a warning when the remote has no such tag.
# With an argument, the ref must match a remote branch (preferred) or tag.
# Sets REF and REF_KIND (tag or branch) in the calling shell.
resolve_engine_ref() {
  local arg="${1:-}" remote latest

  if [[ -n "$arg" ]]; then
    [[ "$arg" != -* ]] || fail "invalid ref: $arg"
    git check-ref-format "refs/heads/$arg" >/dev/null 2>&1 ||
      git check-ref-format "refs/tags/$arg" >/dev/null 2>&1 ||
        fail "invalid ref: $arg"
    remote="$(git ls-remote --heads "$REPO_URL")" ||
      fail "cannot list remote branches: $REPO_URL"
    if printf '%s\n' "$remote" | awk -v r="$arg" '$2 == "refs/heads/" r {found=1} END {exit !found}'; then
      REF="$arg"
      REF_KIND=branch
      return
    fi
    remote="$(git ls-remote --tags "$REPO_URL")" ||
      fail "cannot list remote tags: $REPO_URL"
    if printf '%s\n' "$remote" | awk -v r="$arg" '$2 == "refs/tags/" r || $2 == "refs/tags/" r "^{}" {found=1} END {exit !found}'; then
      REF="$arg"
      REF_KIND=tag
      return
    fi
    fail "ref '$arg' matches neither a remote branch nor a remote tag"
  fi

  remote="$(git ls-remote --tags "$REPO_URL")" ||
    fail "cannot list remote tags: $REPO_URL"
  latest="$(printf '%s\n' "$remote" |
    awk '$2 ~ /^refs\/tags\/v[0-9]+\.[0-9]+\.[0-9]+$/ {name=$2; sub(/^refs\/tags\//, "", name); print name}' |
    sort -V | tail -n 1)"
  if [[ -n "$latest" ]]; then
    REF="$latest"
    REF_KIND=tag
  else
    echo "warning: could not resolve a release for $REPO_URL; falling back to branch $DEFAULT_BRANCH" >&2
    REF="$DEFAULT_BRANCH"
    REF_KIND=branch
  fi
}