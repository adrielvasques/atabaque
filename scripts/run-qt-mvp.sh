#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
build_dir="${BUILD_DIR:-${repo_root}/build}"

if [[ ! -x "${build_dir}/atabaque-studio" ]]; then
  "${repo_root}/scripts/build-qt-mvp.sh"
fi

exec "${build_dir}/atabaque-studio" "$@"
