# Plan 001: Default changelog and update-build to the latest release

## Goal

`changelog` and `update-build` target the latest release tag by default. An
explicit git ref passed as the second positional argument selects a branch or
a tag on the remote.

## Current behavior

- Both actions resolve `BRANCH` in `scripts/engine-source.sh` (default
  `master` for llama.cpp, `main` for basalt) and always track the remote
  branch tip.
- `changelog` summarizes `local HEAD..remote branch tip`.
- `update-build` fetches, checks out the branch, fast-forwards, then builds.

## Facts from investigation

- llama.cpp latest semver tag: `v1.2.0`; basalt: `v0.9.0`.
- llama.cpp also has ~9,200 `bNNNNN` build tags and suffixed variants such as
  `v1.0.0-b12359-b1b770d`. The filter must match `vX.Y.Z` exactly.
- `BRANCH` is used only by `update-build.sh`, `changelog.sh`, and
  `summarize-source-update.sh` (header label). `install-system-service.sh`
  sources `engine-source.sh` but does not use `BRANCH`.
- `summarize-source-update.sh` is called only from `changelog.sh`.

## Design

### Ref resolution (new shared step in `scripts/engine-source.sh`)

After engine setup, resolve the target ref:

- **No argument given:** run `git ls-remote --tags` against the remote, keep
  lines matching `refs/tags/v[0-9]+.[0-9]+.[0-9]+$` (drop `^{}` peel lines),
  sort with `sort -V`, take the last. Result: `REF_KIND=tag`, `REF=<tag>`.
  If no semver tag exists: fall back to the engine default branch with a
  warning (pending confirmation, see open question 1).
- **Argument given:** probe the remote with `ls-remote --heads` and
  `--tags` for an exact match.
  - Branch match: `REF_KIND=branch`, `REF=<name>`.
  - Tag match: `REF_KIND=tag`, `REF=<name>`.
  - Branch takes precedence when a name exists as both.
  - No match: fail with a clear error.

Exports: keep `BRANCH` set to the default branch for compatibility, add
`REF` and `REF_KIND`.

### `scripts/changelog.sh`

- Fetch the resolved ref instead of the branch:
  - branch: `refs/heads/$REF:refs/remotes/origin/$REF` (as today)
  - tag: `refs/tags/$REF` (fetch without force; a moved tag on the remote is
    an error condition worth surfacing)
- `NEW_COMMIT` is the tag commit or the branch tip.
- Keep the "already up to date" warning when `PREVIOUS_COMMIT = NEW_COMMIT`.
- Add an ancestry check: if local HEAD is not an ancestor of the target
  (for example the checkout was previously moved to a branch tip that is
  newer than the latest tag), warn and exit instead of summarizing an empty
  or reversed range (pending confirmation, see open question 2).
- Pass a ref label such as `tag v1.2.0` or `branch master` to the summary
  script; change the header in `summarize-source-update.sh` from
  `(branch: %s)` to accept the supplied label.

### `scripts/update-build.sh`

- **Branch flow (explicit branch argument):** unchanged, including the
  clean-tree check, fast-forward merge, and the guard against local commits
  missing from the remote.
- **Tag flow (default, or explicit tag argument):**
  - require a clean working tree,
  - fetch the tag refspec,
  - check out the tag detached (`git checkout --detach <tag commit>`),
  - skip the fast-forward and local-commits guards (they do not apply to a
    detached checkout),
  - build and report `Building <engine> at tag <REF> (<short sha>)`.
- Clone path: `git clone --branch` accepts tags, but keep it simple: clone
  the default branch as today, then apply the tag flow to move the checkout
  onto the tag.

### `manage-server.sh` usage text

Update the `update-build` and `changelog` lines: default target is the latest
release tag; passing a git ref selects a branch or tag. New arguments to
existing actions are allowed per AGENTS.md.

## Out of scope

- No tests (per AGENTS.md).
- No README changes.
- No changes to `install-system-service.sh`, build scripts, or run/probe
  scripts.

## Decisions (confirmed with the user)

1. Fallback when a remote has no semver tags: use the engine default branch
   and print a warning.
2. `changelog` when local HEAD is not an ancestor of the latest release:
   warn and fall back to the branch-tip comparison for that run.

## Revision 1: Git only resolution (final)

An intermediate revision queried the GitHub API `releases/latest` before the
tag scan, because GitHub marks a latest production release independently of
tag format. The user removed that step to keep resolution simpler: git
commands only, no curl, no JSON parsing, and no GitHub URL detection.

Default resolution stays as designed above: the newest `vX.Y.Z` tag via
`git ls-remote --tags`, and the default branch with a warning when the remote
has no such tag (decision 1 unchanged). Explicit ref arguments are
unaffected.