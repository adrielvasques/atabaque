# Extração de documentos de norma

As normas de referência (SBTVD TV 3.0, ABNT NBR 25608, …) são insumo de
consulta. Os **PDFs e as extrações em Markdown não são versionados**:

- PDFs são pesados e têm distribuição própria.
- As extrações em Markdown são **regeráveis** a partir do PDF.

O `.gitignore` ignora `*.pdf` e `docs/extracted/`. Versionamos apenas o
**mecanismo** (script + esta doc) e a pasta de entrada
[references/](references/) com seu README.

## Fluxo

1. Coloque o PDF em `docs/references/` (ou tenha o caminho dele à mão).
2. Rode a extração:

   ```bash
   ./scripts/atabaque.sh extract <arquivo.pdf> [nome]
   # ex.:
   ./scripts/atabaque.sh extract P_ABNTNBR25608_2025_en-US_Publicação.pdf NBR-25608
   ```

3. A saída vai para `docs/extracted/<nome>/<nome>.md`.

## Implementação

[../scripts/extract-doc.sh](../scripts/extract-doc.sh) usa `pdftotext -layout`
(poppler-utils) para preservar a estrutura de tabelas/colunas e gera um Markdown
mínimo. Para extrações mais ricas (OCR/IA por lotes, com `meta.json` por faixa
de páginas), o ponto de plugue está marcado no script — basta trocar a etapa de
conversão `.txt -> .md`.

Requisito: `sudo apt install poppler-utils`.
