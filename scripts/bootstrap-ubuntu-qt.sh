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
  ninja-build
  gcc
  g++
  libpcap-dev
  zlib1g-dev
  libpcre2-dev
  libssl-dev
  libxml2-dev
  libncurses-dev
  libmicrohttpd-dev
  qt6-base-dev
  qt6-declarative-dev
  qt6-declarative-dev-tools
  qml6-module-qtquick
  qml6-module-qtquick-window
  qml6-module-qtquick-controls
  qml6-module-qtquick-dialogs
  qml6-module-qtquick-layouts
  qml6-module-qtqml
  libgl1-mesa-dev
)

echo "Instalando dependencias para Atabaque Studio + libatsc3 + Qt 6..."
sudo apt-get update
sudo apt-get install -y "${packages[@]}"

echo
echo "Validando dependencias principais..."
pkg-config --modversion libpcap
pkg-config --modversion zlib
pkg-config --modversion libpcre2-8
pkg-config --modversion openssl
pkg-config --modversion libxml-2.0
pkg-config --modversion ncurses
qmake6 -v

echo
echo "Ambiente pronto."
