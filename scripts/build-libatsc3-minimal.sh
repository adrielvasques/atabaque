#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
libatsc3_src="${repo_root}/third_party/libatsc3/src"

if [[ ! -d "${libatsc3_src}" ]]; then
  echo "Nao encontrei third_party/libatsc3/src em ${repo_root}" >&2
  exit 1
fi

missing=0
for pc in libpcap zlib libpcre2-8 openssl libxml-2.0; do
  if ! pkg-config --exists "${pc}"; then
    echo "Dependencia ausente no pkg-config: ${pc}" >&2
    missing=1
  fi
done

ncurses_include_flags=""
ncurses_lib_flags=""
if pkg-config --exists ncurses; then
  ncurses_include_flags="$(pkg-config --cflags ncurses)"
  ncurses_lib_flags="$(pkg-config --libs ncurses)"
elif [[ -f "${repo_root}/.deps/ncurses-dev/usr/include/ncurses.h" ]]; then
  ncurses_include_flags="-I${repo_root}/.deps/ncurses-dev/usr/include"
  ncurses_lib_flags="-L${repo_root}/.deps/ncurses-dev/usr/lib/x86_64-linux-gnu -lncurses -ltinfo"
else
  echo "Dependencia ausente: ncurses headers (libncurses-dev)" >&2
  missing=1
fi

if [[ "${missing}" -ne 0 ]]; then
  echo
  echo "Instale as dependencias primeiro:"
  echo "  ./scripts/setup-libatsc3-ubuntu.sh"
  exit 1
fi

jobs="${JOBS:-$(nproc)}"

# O makefile upstream aponta OpenSSL para ../openssl/build_ssl, mas no nosso
# ambiente usamos os pacotes do Ubuntu para evitar o build_linux.sh invasivo.
make_common=(
  -C "${libatsc3_src}"
  -j"${jobs}"
  CFLAGS="-Wno-nullability-completeness -Wno-expansion-to-defined -Wno-builtin-requires-header -Wno-c++11-extensions -Wno-writable-strings -I${libatsc3_src} -I${libatsc3_src}/../android/atsc3_core/libpcre/include -I${libatsc3_src}/../openssl/build_ssl/include -I${libatsc3_src}/../srt -I${libatsc3_src}/../srt/build/include ${ncurses_include_flags}"
  LOCAL_LD_LIBS="-L/usr/local/lib -lz -lm -lpthread -lpcap -lpcre2-8 -lstdc++ ${ncurses_lib_flags}"
  LOCAL_LD_LIBS_OPENSSL="-lcrypto -lssl"
)

echo "Compilando libatsc3.o..."
make "${make_common[@]}" libatsc3.o

echo
echo "Compilando listener STLTP PCAP -> LLS..."
make "${make_common[@]}" listener_tests/atsc3_lls_listener_test_from_stltp_pcap

echo
echo "Compilando writer STLTP PCAP -> ROUTE/ALC/SLS..."
make "${make_common[@]}" tools/atsc3_alc_listener_mde_writer_from_stltp_pcap

echo
echo "Compilando writer demuxed IP PCAP -> ROUTE/ALC/SLS..."
make "${make_common[@]}" tools/atsc3_alc_listener_mde_writer_from_demuxed_pcap

echo
echo "Build minimo concluido:"
echo "  ${libatsc3_src}/libatsc3.o"
echo "  ${libatsc3_src}/listener_tests/atsc3_lls_listener_test_from_stltp_pcap"
echo "  ${libatsc3_src}/tools/atsc3_alc_listener_mde_writer_from_stltp_pcap"
echo "  ${libatsc3_src}/tools/atsc3_alc_listener_mde_writer_from_demuxed_pcap"
