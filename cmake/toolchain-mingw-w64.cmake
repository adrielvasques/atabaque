# Toolchain de cross-compile para Windows x86_64 via mingw-w64.
#
# Uso (não invoque direto; o scripts/build-windows.sh cuida disso):
#   cmake -S . -B build-windows \
#     -DCMAKE_TOOLCHAIN_FILE=cmake/toolchain-mingw-w64.cmake \
#     -DCMAKE_PREFIX_PATH=/caminho/para/Qt6-mingw
#
# Pré-requisitos (ver docs/build.md):
#   - mingw-w64 (x86_64-w64-mingw32-gcc/g++)
#   - Qt6 compilado para mingw (Core/Gui/Qml/Quick/QuickControls2/Svg/Xml/Concurrent)
#   - dependências de sistema da libatsc3 compiladas para Windows
#     (libpcap/npcap, zlib, pcre2, openssl, libxml2) — este é o passo trabalhoso.

set(CMAKE_SYSTEM_NAME Windows)
set(CMAKE_SYSTEM_PROCESSOR x86_64)

set(TOOLCHAIN_PREFIX x86_64-w64-mingw32)

set(CMAKE_C_COMPILER   ${TOOLCHAIN_PREFIX}-gcc)
set(CMAKE_CXX_COMPILER ${TOOLCHAIN_PREFIX}-g++)
set(CMAKE_RC_COMPILER  ${TOOLCHAIN_PREFIX}-windres)

# Procura libs/headers no sysroot do mingw; programas no host.
set(CMAKE_FIND_ROOT_PATH /usr/${TOOLCHAIN_PREFIX})
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
