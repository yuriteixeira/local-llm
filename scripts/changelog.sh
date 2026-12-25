#!/usr/bin/env bash
set -euo pipefail

fail() {
  echo "error: $*" >&2
  exit 1
}

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
REF_ARG="${2:-}"
source "$ROOT_DIR/scripts/engine-source.sh" "$@"
[[ -e "$SRC_DIR/.git" ]] || fail "no source checkout: $SRC_DIR; clone the source before requesting a changelog"

resolve_engine_ref "$REF_ARG"

fetch_ref_commit() {
  case "$REF_KIND" in
    branch)
      git -C "$SRC_DIR" fetch origin "refs/heads/$REF:refs/remotes/origin/$REF"
      git -C "$SRC_DIR" rev-parse "refs/remotes/origin/$REF"
      ;;
    tag)
      git -C "$SRC_DIR" fetch origin "refs/tags/$REF:refs/tags/$REF"
      git -C "$SRC_DIR" rev-parse "refs/tags/$REF^{commit}"
      ;;
  esac
}

PREVIOUS_COMMIT="$(git -C "$SRC_DIR" rev-parse HEAD)"
NEW_COMMIT="$(fetch_ref_commit)"

if [[ "$REF_KIND" == tag ]]; then
  if [[ "$PREVIOUS_COMMIT" = "$NEW_COMMIT" ]]; then
    echo "warning: $ENGINE is already at the latest release tag $REF ($NEW_COMMIT); no report was generated" >&2
    exit 0
  fi
  if ! git -C "$SRC_DIR" merge-base --is-ancestor "$PREVIOUS_COMMIT" "$NEW_COMMIT"; then
    if [[ -n "$REF_ARG" ]]; then
      fail "checkout is not an ancestor of tag $REF; the commit range would be empty; pass a branch ref instead"
    fi
    echo "warning: checkout is not on the lineage of release $REF; comparing against branch $DEFAULT_BRANCH instead" >&2
    REF_KIND=branch
    REF="$DEFAULT_BRANCH"
    NEW_COMMIT="$(fetch_ref_commit)"
  fi
fi

if [[ "$REF_KIND" == branch && "$PREVIOUS_COMMIT" = "$NEW_COMMIT" ]]; then
  echo "warning: $ENGINE (branch: $REF) is already at the latest remote commit $NEW_COMMIT; no report was generated" >&2
  exit 0
fi

command -v pi >/dev/null 2>&1 || fail 'pi is required for changelog'
PRESET_FILE="${PRESET:-$DEFAULT_PRESET}"
if [[ ! -r "$PRESET_FILE" ]]; then
  [[ -z "${PRESET:-}" ]] || fail "cannot read preset file: $PRESET_FILE"
  echo "warning: no preset file for $ENGINE; preset relevance cannot be assessed" >&2
  PRESET_FILE=''
fi
if [[ "$REF_KIND" == tag ]]; then
  REF_LABEL="tag: $REF"
else
  REF_LABEL="branch: $REF"
fi
REPORT_DATE="$(date +%F)"
SUMMARY_FILE="/tmp/engine-$ENGINE-summary-$REPORT_DATE.md"
echo "Prompt started: Pi is summarizing commits ${PREVIOUS_COMMIT:0:7}..${NEW_COMMIT:0:7} (this can take a while)"
bash "$ROOT_DIR/scripts/summarize-source-update.sh" \
  "$SRC_DIR" "$PREVIOUS_COMMIT" "$NEW_COMMIT" "$SUMMARY_FILE" "$ENGINE" "$REF_LABEL" "$REPORT_DATE" "$PRESET_FILE"