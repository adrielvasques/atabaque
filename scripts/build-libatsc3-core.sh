#!/usr/bin/env bash
set -euo pipefail

repo_root="${REPO_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
libatsc3_src="${repo_root}/third_party/libatsc3/src"
archive="${LIBATSC3_ARCHIVE:-${repo_root}/build/third_party/libatsc3/libatsc3_core.a}"

if [[ ! -f "${libatsc3_src}/makefile" ]]; then
  echo "Nao encontrei o fonte da libatsc3 em ${libatsc3_src}" >&2
  exit 1
fi

missing=0
for pc in libpcap zlib libpcre2-8 openssl libxml-2.0; do
  if ! pkg-config --exists "${pc}"; then
    echo "Dependencia ausente no pkg-config: ${pc}" >&2
    missing=1
  fi
done

if [[ "${missing}" -ne 0 ]]; then
  echo
  echo "Instale as dependencias primeiro:"
  echo "  ./scripts/bootstrap-ubuntu-qt.sh"
  exit 1
fi

jobs="${JOBS:-$(nproc)}"
mkdir -p "$(dirname "${archive}")"

ncurses_include_flags=""
ncurses_lib_flags="-lncurses -ltinfo"
if pkg-config --exists ncurses; then
  ncurses_include_flags="$(pkg-config --cflags ncurses)"
  ncurses_lib_flags="$(pkg-config --libs ncurses)"
elif [[ -f "${repo_root}/.deps/ncurses-dev/usr/include/ncurses.h" ]]; then
  ncurses_include_flags="-I${repo_root}/.deps/ncurses-dev/usr/include"
  ncurses_lib_flags="-L${repo_root}/.deps/ncurses-dev/usr/lib/x86_64-linux-gnu -lncurses -ltinfo"
fi

cflags="-Wno-nullability-completeness -Wno-expansion-to-defined -Wno-builtin-requires-header -Wno-c++11-extensions -Wno-writable-strings"
cflags+=" -I${libatsc3_src}"
cflags+=" -I${libatsc3_src}/../android/atsc3_core/libpcre/include"
cflags+=" -I${libatsc3_src}/../openssl/build_ssl/include"
cflags+=" -I${libatsc3_src}/../srt"
cflags+=" -I${libatsc3_src}/../srt/build/include"
cflags+=" ${ncurses_include_flags}"

ld_libs="-L/usr/local/lib -lz -lm -lpthread -lpcap -lpcre2-8 -lstdc++ ${ncurses_lib_flags}"

echo "Compilando libatsc3.o a partir do fonte..."
make -C "${libatsc3_src}" \
  -j"${jobs}" \
  CFLAGS="${cflags}" \
  LOCAL_LD_LIBS="${ld_libs}" \
  LOCAL_LD_LIBS_OPENSSL="-lcrypto -lssl" \
  libatsc3.o

echo "Gerando archive estatico: ${archive}"
rm -f "${archive}"
ar rcs "${archive}" "${libatsc3_src}/libatsc3.o"
ranlib "${archive}"

echo "libatsc3 core pronto: ${archive}"
