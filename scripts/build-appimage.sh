#!/usr/bin/env bash
#
# Gera um AppImage da Atabaque Studio a partir do bundle standalone.
# Reusa dist/AtabaqueStudio (criado por package-standalone-linux.sh) como AppDir.
#
# Uso:
#   ./scripts/build-appimage.sh
#
# Requer rede na primeira execucao para baixar o appimagetool (cacheado em dist/).
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
dist_root="${repo_root}/dist"
bundle_dir="${dist_root}/AtabaqueStudio"
appdir="${dist_root}/AtabaqueStudio.AppDir"
icon_src="${repo_root}/assets/atabaque-icon.png"
out="${dist_root}/AtabaqueStudio-x86_64.AppImage"

# 1) Garante o bundle standalone.
if [[ ! -x "${bundle_dir}/bin/atabaque-studio" ]]; then
  echo "Bundle nao encontrado; gerando via package-standalone-linux.sh..."
  "${repo_root}/scripts/package-standalone-linux.sh"
fi

# 2) Monta o AppDir a partir do bundle.
rm -rf "${appdir}"
mkdir -p "${appdir}/usr"
cp -a "${bundle_dir}/bin"     "${appdir}/usr/bin"
cp -a "${bundle_dir}/lib"     "${appdir}/usr/lib"
cp -a "${bundle_dir}/plugins" "${appdir}/usr/plugins"
cp -a "${bundle_dir}/qml"     "${appdir}/usr/qml"

# Icone (raiz do AppDir + hicolor).
cp "${icon_src}" "${appdir}/atabaque-studio.png"
mkdir -p "${appdir}/usr/share/icons/hicolor/256x256/apps"
cp "${icon_src}" "${appdir}/usr/share/icons/hicolor/256x256/apps/atabaque-studio.png"

# .desktop (raiz + share/applications).
desktop_body='[Desktop Entry]
Type=Application
Name=Atabaque Studio
GenericName=Analisador TV 3.0
Comment=Analisador de sinalizacao TV 3.0 / ATSC 3.0 (LLS/SLS/ROUTE)
Exec=atabaque-studio
Icon=atabaque-studio
Categories=Network;Utility;Development;
Terminal=false'
printf '%s\n' "${desktop_body}" > "${appdir}/atabaque-studio.desktop"
mkdir -p "${appdir}/usr/share/applications"
cp "${appdir}/atabaque-studio.desktop" "${appdir}/usr/share/applications/atabaque-studio.desktop"

# AppRun: aponta libs/plugins/qml embarcados.
cat > "${appdir}/AppRun" <<'EOF'
#!/usr/bin/env bash
HERE="$(dirname "$(readlink -f "${0}")")"
export LD_LIBRARY_PATH="${HERE}/usr/lib${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"
export QT_PLUGIN_PATH="${HERE}/usr/plugins"
export QT_QPA_PLATFORM_PLUGIN_PATH="${HERE}/usr/plugins/platforms"
export QML2_IMPORT_PATH="${HERE}/usr/qml"
export QML_IMPORT_PATH="${HERE}/usr/qml"
exec "${HERE}/usr/bin/atabaque-studio" "$@"
EOF
chmod +x "${appdir}/AppRun"

# 3) appimagetool (system, cache em dist/, ou baixa do GitHub).
tool=""
if command -v appimagetool >/dev/null 2>&1; then
  tool="$(command -v appimagetool)"
else
  cached="${dist_root}/appimagetool-x86_64.AppImage"
  if [[ ! -x "${cached}" ]]; then
    echo "Baixando appimagetool..."
    url="https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-x86_64.AppImage"
    if command -v curl >/dev/null 2>&1; then
      curl -fL -o "${cached}" "${url}"
    else
      wget -O "${cached}" "${url}"
    fi
    chmod +x "${cached}"
  fi
  tool="${cached}"
fi

# 4) Gera o AppImage (--appimage-extract-and-run dispensa FUSE para o proprio tool).
echo "Gerando AppImage com: ${tool}"
ARCH=x86_64 "${tool}" --appimage-extract-and-run "${appdir}" "${out}" \
  || ARCH=x86_64 "${tool}" "${appdir}" "${out}"

chmod +x "${out}"
echo
echo "AppImage gerado:"
echo "  ${out}"
