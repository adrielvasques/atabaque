#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
libatsc3_dir="${repo_root}/third_party/libatsc3"
libatsc3_repo="${LIBATSC3_REPO:-https://github.com/kansonkong/libatsc3.git}"
libatsc3_ref="${LIBATSC3_REF:-879c7bad71739e81630e14db7fff627817919d19}"
patch_file="${repo_root}/patches/libatsc3-tv30-lls-table-ids.patch"

mkdir -p "${repo_root}/third_party"

if [[ ! -d "${libatsc3_dir}/.git" ]]; then
  echo "Clonando libatsc3 em third_party/libatsc3..."
  git clone "${libatsc3_repo}" "${libatsc3_dir}"
fi

echo "Fixando libatsc3 em ${libatsc3_ref}..."
git -C "${libatsc3_dir}" fetch --all --tags
git -C "${libatsc3_dir}" checkout "${libatsc3_ref}"

if rg -q "BAMT = 0x90" "${libatsc3_dir}/src/atsc3_lls_types.h"; then
  echo "Patch TV 3.0 BAMT/TBSAT ja aplicado."
else
  echo "Aplicando patch TV 3.0 BAMT/TBSAT..."
  git -C "${libatsc3_dir}" apply "${patch_file}"
fi

echo "Dependencias third_party prontas."
