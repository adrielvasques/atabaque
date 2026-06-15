#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
build_dir="${BUILD_DIR:-${repo_root}/build}"
build_type="${BUILD_TYPE:-Debug}"

generator_args=()
generator_name="Unix Makefiles"
if command -v ninja >/dev/null 2>&1; then
  generator_args=(-G Ninja)
  generator_name="Ninja"
fi

if [[ -f "${build_dir}/CMakeCache.txt" ]]; then
  cached_generator="$(
    sed -n 's/^CMAKE_GENERATOR:INTERNAL=//p' "${build_dir}/CMakeCache.txt" | head -1
  )"
  if [[ -n "${cached_generator}" && "${cached_generator}" != "${generator_name}" ]]; then
    echo "Gerador CMake mudou de '${cached_generator}' para '${generator_name}'. Limpando ${build_dir}..."
    rm -rf "${build_dir}"
  fi
fi

cmake -S "${repo_root}" -B "${build_dir}" "${generator_args[@]}" \
  -DCMAKE_BUILD_TYPE="${build_type}"

cmake --build "${build_dir}" --target atabaque-studio --parallel "${JOBS:-$(nproc)}"

echo
echo "Binario:"
echo "  ${build_dir}/atabaque-studio"

if [[ "${SKIP_STANDALONE:-0}" != "1" ]]; then
  "${repo_root}/scripts/package-standalone-linux.sh"
fi
