#!/usr/bin/env bash
#
# extract-doc.sh — extrai um documento de norma (PDF) para Markdown.
#
# Os PDFs das normas e as extrações NÃO são versionados (ver .gitignore):
# são pesados e/ou regeráveis. Coloque o PDF em docs/references/ (ou passe o
# caminho) e rode a extração; a saída vai para docs/extracted/<nome>/.
#
# Uso:
#   ./scripts/extract-doc.sh <arquivo.pdf> [nome]
#   ./scripts/atabaque.sh extract <arquivo.pdf> [nome]
#
# Requer: pdftotext (poppler-utils).  sudo apt install poppler-utils
#
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
in_dir="${repo_root}/docs/references"
out_root="${repo_root}/docs/extracted"

note() { printf '\033[1;33m▸\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m✗\033[0m %s\n' "$*" >&2; exit 1; }

pdf="${1:-}"
[[ -n "${pdf}" ]] || die "uso: extract-doc.sh <arquivo.pdf> [nome]"
# Aceita caminho absoluto, relativo, ou só o nome dentro de docs/references/.
[[ -f "${pdf}" ]] || pdf="${in_dir}/${pdf}"
[[ -f "${pdf}" ]] || die "PDF não encontrado: ${1} (coloque-o em ${in_dir}/)"

command -v pdftotext >/dev/null 2>&1 || die "pdftotext ausente — sudo apt install poppler-utils"

name="${2:-$(basename "${pdf}" .pdf)}"
out_dir="${out_root}/${name}"
mkdir -p "${out_dir}"

note "Extraindo '${pdf}' → ${out_dir}/${name}.md"
# -layout preserva a estrutura das tabelas/colunas da norma.
pdftotext -layout -enc UTF-8 "${pdf}" "${out_dir}/${name}.txt"

# .txt -> .md mínimo (cabeçalho + corpo). Pipelines mais ricos (OCR/IA por
# lotes, como em docs/extracted/.../batches) podem ser plugados aqui.
{
  printf '# %s\n\n' "${name}"
  printf '> Extraído de %s em %s\n\n' "$(basename "${pdf}")" "$(date -I)"
  printf '```\n'
  cat "${out_dir}/${name}.txt"
  printf '\n```\n'
} > "${out_dir}/${name}.md"
rm -f "${out_dir}/${name}.txt"

note "Pronto: ${out_dir}/${name}.md"
note "(docs/extracted/ não é versionado — é regerável a partir do PDF.)"
