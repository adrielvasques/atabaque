#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
build_dir="${BUILD_DIR:-${repo_root}/build}"
dist_root="${DIST_ROOT:-${repo_root}/dist}"
bundle_dir="${BUNDLE_DIR:-${dist_root}/AtabaqueStudio}"
app_bin="${build_dir}/atabaque-studio"

if [[ ! -x "${app_bin}" ]]; then
  echo "Binario nao encontrado: ${app_bin}" >&2
  echo "Rode ./scripts/build-qt-mvp.sh primeiro." >&2
  exit 1
fi

qt_qml_dir="$(qtpaths6 --query QT_INSTALL_QML 2>/dev/null || true)"
qt_plugins_dir="$(qtpaths6 --query QT_INSTALL_PLUGINS 2>/dev/null || true)"

if [[ -z "${qt_qml_dir}" || ! -d "${qt_qml_dir}" ]]; then
  echo "Nao consegui localizar QT_INSTALL_QML via qtpaths6." >&2
  exit 1
fi

if [[ -z "${qt_plugins_dir}" || ! -d "${qt_plugins_dir}" ]]; then
  echo "Nao consegui localizar QT_INSTALL_PLUGINS via qtpaths6." >&2
  exit 1
fi

rm -rf "${bundle_dir}"
mkdir -p \
  "${bundle_dir}/bin" \
  "${bundle_dir}/lib" \
  "${bundle_dir}/plugins" \
  "${bundle_dir}/qml"

cp -L "${app_bin}" "${bundle_dir}/bin/atabaque-studio"
chmod +x "${bundle_dir}/bin/atabaque-studio"

declare -A copied_libs=()

is_system_runtime_library() {
  local base="$1"
  case "${base}" in
    ld-linux-*|ld-*.so*|linux-vdso.so*|libc.so.*|libpthread.so.*|libdl.so.*|librt.so.*)
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}

copy_library_with_deps() {
  local source="$1"
  local real_source
  local base
  local dest

  [[ -f "${source}" ]] || return 0

  real_source="$(readlink -f "${source}")"
  base="$(basename "${source}")"

  if is_system_runtime_library "${base}"; then
    return 0
  fi

  if [[ -n "${copied_libs[${real_source}]:-}" ]]; then
    return 0
  fi
  copied_libs["${real_source}"]=1

  dest="${bundle_dir}/lib/${base}"
  cp -L "${source}" "${dest}"
  chmod u+w "${dest}" 2>/dev/null || true

  copy_binary_dependencies "${dest}"
}

copy_binary_dependencies() {
  local binary="$1"
  local line
  local dep

  while IFS= read -r line; do
    dep=""

    if [[ "${line}" =~ "=>" ]]; then
      dep="$(awk '{print $3}' <<<"${line}")"
    else
      dep="$(awk '{print $1}' <<<"${line}")"
    fi

    if [[ "${dep}" == /* && -f "${dep}" ]]; then
      copy_library_with_deps "${dep}"
    fi
  done < <(ldd "${binary}" 2>/dev/null || true)
}

copy_qt_qml_module() {
  local module="$1"
  local source="${qt_qml_dir}/${module}"
  local target="${bundle_dir}/qml/${module}"

  if [[ -d "${source}" ]]; then
    mkdir -p "$(dirname "${target}")"
    cp -a "${source}" "${target}"
  fi
}

copy_qt_plugin_group() {
  local group="$1"
  local source="${qt_plugins_dir}/${group}"
  local target="${bundle_dir}/plugins/${group}"

  if [[ -d "${source}" ]]; then
    mkdir -p "$(dirname "${target}")"
    cp -a "${source}" "${target}"
  fi
}

copy_binary_dependencies "${bundle_dir}/bin/atabaque-studio"

copy_qt_qml_module "QtQml"
copy_qt_qml_module "QtQuick"

for plugin_group in \
  platforms \
  xcbglintegrations \
  imageformats \
  iconengines \
  platformthemes \
  styles \
  tls \
  networkinformation \
  generic; do
  copy_qt_plugin_group "${plugin_group}"
done

while IFS= read -r so_file; do
  copy_binary_dependencies "${so_file}"
done < <(find "${bundle_dir}/plugins" "${bundle_dir}/qml" -type f -name '*.so*' 2>/dev/null | sort)

cat > "${bundle_dir}/run.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

app_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

export LD_LIBRARY_PATH="${app_dir}/lib${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"
export QT_PLUGIN_PATH="${app_dir}/plugins"
export QT_QPA_PLATFORM_PLUGIN_PATH="${app_dir}/plugins/platforms"
export QML2_IMPORT_PATH="${app_dir}/qml"
export QT_QUICK_CONTROLS_STYLE="${QT_QUICK_CONTROLS_STYLE:-Basic}"

exec "${app_dir}/bin/atabaque-studio" "$@"
EOF
chmod +x "${bundle_dir}/run.sh"

cat > "${bundle_dir}/README.txt" <<EOF
Atabaque Studio standalone Linux bundle

Como rodar:
  ./run.sh

Modo headless:
  ./run.sh --pcap /caminho/captura.pcap --output /tmp/atabaque-runs

Notas:
- Este bundle inclui as bibliotecas Qt, plugins Qt e modulos QML necessarios para este build.
- Ainda depende de um Linux x86_64 compativel com a libc do sistema onde foi gerado.
EOF

(
  cd "${dist_root}"
  tar -czf "AtabaqueStudio-linux-x86_64.tar.gz" "AtabaqueStudio"
)

run_file="${dist_root}/AtabaqueStudio-linux-x86_64.run"
cat > "${run_file}" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

payload_line="$(awk '/^__ATABAQUE_PAYLOAD_BELOW__$/ { print NR + 1; exit 0; }' "$0")"
if [[ -z "${payload_line}" ]]; then
  echo "Payload nao encontrado neste executavel." >&2
  exit 1
fi

work_dir="${TMPDIR:-/tmp}/atabaque-studio-${USER:-user}-$$"
cleanup() {
  rm -rf "${work_dir}"
}
trap cleanup EXIT INT TERM

mkdir -p "${work_dir}"
tail -n +"${payload_line}" "$0" | tar -xzf - -C "${work_dir}"
"${work_dir}/AtabaqueStudio/run.sh" "$@"
exit $?

__ATABAQUE_PAYLOAD_BELOW__
EOF
cat "${dist_root}/AtabaqueStudio-linux-x86_64.tar.gz" >> "${run_file}"
chmod +x "${run_file}"

echo
echo "Bundle standalone:"
echo "  ${bundle_dir}"
echo "Arquivo compactado:"
echo "  ${dist_root}/AtabaqueStudio-linux-x86_64.tar.gz"
echo "Executavel unico:"
echo "  ${run_file}"
