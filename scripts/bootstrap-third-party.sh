#!/usr/bin/env bash
set -euo pipefail

# A libatsc3 agora é VENDORIZADA: o código (enxuto, com o patch TV 3.0 já
# aplicado) vive em third_party/libatsc3 dentro deste repositório. Não há mais
# submódulo. Este script só valida a presença/patch; e, como fallback, clona o
# upstream caso a pasta esteja ausente (ex.: alguém apagou).

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
libatsc3_dir="${repo_root}/third_party/libatsc3"
libatsc3_repo="${LIBATSC3_REPO:-https://github.com/kansonkong/libatsc3.git}"
libatsc3_ref="${LIBATSC3_REF:-879c7bad71739e81630e14db7fff627817919d19}"
patch_file="${repo_root}/patches/libatsc3-tv30-lls-table-ids.patch"
types_h="${libatsc3_dir}/src/atsc3_lls_types.h"

# 1) Caminho normal: libatsc3 vendorizada presente.
if [[ -f "${libatsc3_dir}/src/makefile" ]]; then
  if grep -q "BAMT = 0x90" "${types_h}" 2>/dev/null; then
    echo "libatsc3 vendorizada presente e com patch TV 3.0 (BAMT/TBSAT). Nada a fazer."
  else
    echo "libatsc3 presente, mas sem o patch TV 3.0. Aplicando..."
    patch -d "${libatsc3_dir}" -p1 < "${patch_file}"
  fi
  echo "Dependencias third_party prontas."
  exit 0
fi

# 2) Fallback: pasta ausente -> clona o upstream, fixa o commit e aplica o patch.
echo "libatsc3 ausente; clonando upstream como fallback..."
mkdir -p "${repo_root}/third_party"
git clone "${libatsc3_repo}" "${libatsc3_dir}"
git -C "${libatsc3_dir}" fetch --all --tags
git -C "${libatsc3_dir}" checkout "${libatsc3_ref}"

if grep -q "BAMT = 0x90" "${types_h}" 2>/dev/null; then
  echo "Patch TV 3.0 BAMT/TBSAT ja aplicado."
else
  echo "Aplicando patch TV 3.0 BAMT/TBSAT..."
  git -C "${libatsc3_dir}" apply "${patch_file}"
fi

echo "Dependencias third_party prontas."
