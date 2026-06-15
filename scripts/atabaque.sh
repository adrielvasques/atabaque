#!/usr/bin/env bash
#
# atabaque.sh — utilitário único do Atabaque Studio.
# Reúne os scripts soltos numa CLI só, com subcomandos e logs opcionais.
#
# Uso:
#   ./scripts/atabaque.sh [--logs|-v] <comando> [args...]
#
# Comandos:
#   bootstrap   Prepara dependências (libatsc3 + Qt/build deps) — 1ª vez.
#   build       Compila o app (Linux) e empacota o bundle standalone.
#   run         Compila se preciso e abre a GUI.
#   appimage    Gera o AppImage (dist/AtabaqueStudio-x86_64.AppImage).
#   windows     Cross-compila para Windows (mingw-w64) — ver docs/build.md.
#   extract     Extrai um PDF de norma para Markdown (ver docs/extraction.md).
#   headless    Roda a extração headless: atabaque.sh headless <pcap> [saida]
#   clean       Remove build/ e dist/.
#   help        Mostra esta ajuda.
#
# Flags globais:
#   --logs, -v  Liga logs de desenvolvimento (export ATABAQUE_LOG=1; build verboso).
#               Use --logs --logs (ou ATABAQUE_LOG=2) para nível debug.
#
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
scripts_dir="${repo_root}/scripts"

# ----- macro de logs do próprio script -----
: "${ATABAQUE_LOG:=0}"
VERBOSE="${ATABAQUE_LOG}"

log()  { [[ "${VERBOSE}" -ge 1 ]] && printf '\033[2m[atabaque]\033[0m %s\n' "$*" >&2 || true; }
info() { printf '\033[1;33m▸\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m✗\033[0m %s\n' "$*" >&2; exit 1; }
run()  { log "exec: $*"; "$@"; }

usage() { sed -n '3,40p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

# ----- parse de flags globais (antes do comando) -----
while [[ $# -gt 0 ]]; do
  case "${1:-}" in
    --logs|-v) VERBOSE=$(( VERBOSE >= 1 ? VERBOSE + 1 : 1 )); shift ;;
    -h|--help) usage; exit 0 ;;
    --) shift; break ;;
    -*) die "flag desconhecida: $1 (use --help)" ;;
    *) break ;;
  esac
done

export ATABAQUE_LOG="${VERBOSE}"
[[ "${VERBOSE}" -ge 1 ]] && log "logs ligados (nível ${VERBOSE})"

cmd="${1:-help}"; shift || true

case "${cmd}" in
  bootstrap)
    info "Preparando third_party (libatsc3 + patch TV 3.0)…"
    run "${scripts_dir}/bootstrap-third-party.sh"
    info "Instalando dependências Qt/build…"
    run "${scripts_dir}/bootstrap-ubuntu-qt.sh"
    ;;

  build)
    info "Compilando Atabaque Studio (Linux)…"
    [[ "${VERBOSE}" -ge 2 ]] && set -x
    run "${scripts_dir}/build-qt-mvp.sh" "$@"
    ;;

  run)
    info "Abrindo o Atabaque Studio…"
    # ATABAQUE_LOG já exportado: a GUI emite os logs de desenvolvimento.
    run "${scripts_dir}/run-qt-mvp.sh" "$@"
    ;;

  appimage)
    info "Gerando AppImage…"
    run "${scripts_dir}/build-appimage.sh" "$@"
    ;;

  windows)
    info "Cross-compile para Windows (mingw-w64)…"
    run "${scripts_dir}/build-windows.sh" "$@"
    ;;

  extract)
    info "Extraindo documento…"
    run "${scripts_dir}/extract-doc.sh" "$@"
    ;;

  headless)
    [[ $# -ge 1 ]] || die "uso: atabaque.sh headless <pcap> [saida]"
    bin="${repo_root}/build/atabaque-studio"
    [[ -x "${bin}" ]] || run "${scripts_dir}/build-qt-mvp.sh"
    pcap="$1"; out="${2:-/tmp/atabaque-runs}"
    info "Extração headless: ${pcap} → ${out}"
    run "${bin}" --pcap "${pcap}" --output "${out}"
    ;;

  clean)
    info "Limpando build/ e dist/…"
    run rm -rf "${repo_root}/build" "${repo_root}/dist"
    ;;

  help|-h|--help) usage ;;
  *) die "comando desconhecido: ${cmd} (use 'help')" ;;
esac
