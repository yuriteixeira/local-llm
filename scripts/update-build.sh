#!/usr/bin/env bash
set -euo pipefail

fail() {
  echo "error: $*" >&2
  exit 1
}

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
REF_ARG="${2:-}"
source "$ROOT_DIR/scripts/engine-source.sh" "$@"
[[ -f "$BUILD_SCRIPT" ]] || fail "missing build script: $BUILD_SCRIPT"
resolve_engine_ref "$REF_ARG"

if [[ ! -e "$SRC_DIR" ]]; then
  git clone --branch "$DEFAULT_BRANCH" --single-branch "$REPO_URL" "$SRC_DIR"
else
  [[ -e "$SRC_DIR/.git" ]] || fail "source directory is not a Git checkout: $SRC_DIR"
fi
[[ -z "$(git -C "$SRC_DIR" status --porcelain)" ]] ||
  fail 'source has local changes; commit or stash them before updating'

if [[ "$REF_KIND" == tag ]]; then
  git -C "$SRC_DIR" fetch origin "refs/tags/$REF:refs/tags/$REF"
  git -C "$SRC_DIR" checkout --detach "$(git -C "$SRC_DIR" rev-parse "refs/tags/$REF")"
  TARGET="tag $REF at $(git -C "$SRC_DIR" rev-parse --short HEAD)"
else
  git -C "$SRC_DIR" fetch origin "refs/heads/$REF:refs/remotes/origin/$REF"
  if git -C "$SRC_DIR" show-ref --verify --quiet "refs/heads/$REF"; then
    git -C "$SRC_DIR" checkout "$REF"
  else
    git -C "$SRC_DIR" checkout --no-track -b "$REF" "refs/remotes/origin/$REF"
  fi
  git -C "$SRC_DIR" merge --ff-only "refs/remotes/origin/$REF"
  [[ "$(git -C "$SRC_DIR" rev-parse HEAD)" = "$(git -C "$SRC_DIR" rev-parse "refs/remotes/origin/$REF")" ]] ||
    fail 'local branch has commits not present on the remote; resolve them before building'
  TARGET="branch $REF at $(git -C "$SRC_DIR" rev-parse --short HEAD)"
fi

echo "Building $ENGINE from $TARGET"
exec bash "$BUILD_SCRIPT"