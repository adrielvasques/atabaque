#!/usr/bin/env bash
set -euo pipefail

if [[ -r /etc/os-release ]]; then
  # shellcheck disable=SC1091
  . /etc/os-release
else
  echo "Nao foi possivel detectar o sistema operacional." >&2
  exit 1
fi

if [[ "${ID:-}" != "ubuntu" && "${ID_LIKE:-}" != *"debian"* ]]; then
  echo "Este script foi feito para Ubuntu/Debian. Sistema detectado: ${PRETTY_NAME:-desconhecido}" >&2
  exit 1
fi

packages=(
  build-essential
  pkg-config
  git
  make
  cmake
  gcc
  g++
  libpcap-dev
  zlib1g-dev
  libpcre2-dev
  libssl-dev
  libxml2-dev
  libncurses-dev
  libmicrohttpd-dev
  valgrind
  tcl
)

echo "Instalando dependencias base da libatsc3 para Ubuntu/Debian..."
sudo apt-get update
sudo apt-get install -y "${packages[@]}"

echo
echo "Validando headers/bibliotecas via pkg-config..."
pkg-config --modversion libpcap
pkg-config --modversion zlib
pkg-config --modversion libpcre2-8
pkg-config --modversion openssl
pkg-config --modversion libxml-2.0

echo
echo "Ambiente base pronto para compilar os alvos PCAP/STLTP/LLS/SLS da libatsc3."
