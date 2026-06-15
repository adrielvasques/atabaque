#!/usr/bin/env bash
#
# build-windows.sh — cross-compile do Atabaque Studio para Windows x86_64
# via mingw-w64. SCAFFOLD: verifica o toolchain e configura/compila se ele
# existir; caso contrário, explica o que falta. Ver docs/build.md.
#
# Variáveis:
#   QT_WIN_PREFIX   raiz do Qt6 compilado para mingw (CMAKE_PREFIX_PATH).
#   BUILD_DIR       diretório de build (default: build-windows).
#   JOBS            paralelismo (default: nproc).
#
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
build_dir="${BUILD_DIR:-${repo_root}/build-windows}"
toolchain="${repo_root}/cmake/toolchain-mingw-w64.cmake"
prefix="${TOOLCHAIN_PREFIX:-x86_64-w64-mingw32}"

note() { printf '\033[1;33m▸\033[0m %s\n' "$*" >&2; }
fail() { printf '\033[1;31m✗\033[0m %s\n' "$*" >&2; }

missing=0
if ! command -v "${prefix}-g++" >/dev/null 2>&1; then
  fail "Toolchain mingw-w64 não encontrado (${prefix}-g++)."
  echo "    Ubuntu/Debian:  sudo apt install mingw-w64" >&2
  missing=1
fi
if [[ -z "${QT_WIN_PREFIX:-}" ]]; then
  fail "QT_WIN_PREFIX não definido (raiz do Qt6 para mingw)."
  echo "    Ex.: export QT_WIN_PREFIX=/opt/Qt/6.x.x/mingw_64" >&2
  echo "    Sem um Qt6 compilado para Windows não há como linkar a GUI." >&2
  missing=1
fi

if [[ "${missing}" -ne 0 ]]; then
  cat >&2 <<'EOF'

Cross-compile para Windows ainda não está pronto neste ambiente.
Falta o toolchain acima. Além do Qt6-mingw, a libatsc3 depende de
libpcap(npcap)/zlib/pcre2/openssl/libxml2 compilados para Windows —
esse é o passo mais trabalhoso. Os passos completos estão em docs/build.md.

Quando o toolchain existir, este script roda:
  cmake -S . -B build-windows \
    -DCMAKE_TOOLCHAIN_FILE=cmake/toolchain-mingw-w64.cmake \
    -DCMAKE_PREFIX_PATH="$QT_WIN_PREFIX"
  cmake --build build-windows
EOF
  exit 2
fi

note "Configurando build Windows em ${build_dir}…"
cmake -S "${repo_root}" -B "${build_dir}" \
  -DCMAKE_TOOLCHAIN_FILE="${toolchain}" \
  -DCMAKE_PREFIX_PATH="${QT_WIN_PREFIX}" \
  -DCMAKE_BUILD_TYPE="${BUILD_TYPE:-Release}"

note "Compilando…"
cmake --build "${build_dir}" --parallel "${JOBS:-$(nproc)}"

note "Binário: ${build_dir}/atabaque-studio.exe"
note "Lembre de copiar as DLLs do Qt (windeployqt) ao distribuir."
