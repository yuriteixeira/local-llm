#!/usr/bin/env bash
# Remove a build directory whose CMake cache was generated from a different
# source directory. Moving the repository (for example, renaming the engines
# folder) moves the source paths, and a cache with the old paths makes cmake
# refuse to configure. The caller supplies the source and build directories.
set -euo pipefail

src_dir="${1:?usage: ensure-fresh-build-dir.sh <src-dir> <build-dir>}"
build_dir="${2:?usage: ensure-fresh-build-dir.sh <src-dir> <build-dir>}"

cache="$build_dir/CMakeCache.txt"
[[ -f "$cache" ]] || exit 0

cache_home="$(sed -n 's/^CMAKE_HOME_DIRECTORY:INTERNAL=//p' "$cache")"
if [[ -n "$cache_home" && "$cache_home" != "$src_dir" ]]; then
  echo "removing build directory with a cache from another source path:"
  echo "  cache was generated from: $cache_home"
  echo "  source is now:            $src_dir"
  rm -rf "$build_dir"
fi