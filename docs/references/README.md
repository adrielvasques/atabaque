# Referências (normas)

Pasta de **entrada** para os documentos de norma usados como referência
(SBTVD TV 3.0, ABNT NBR 25608, etc.).

Os **PDFs não são versionados** (`.gitignore` ignora `*.pdf`): são pesados e
têm distribuição própria. Baixe-os e coloque aqui, depois rode a extração:

```bash
./scripts/atabaque.sh extract P_ABNTNBR25608_2025_en-US_Publicação.pdf NBR-25608
```

A saída em Markdown vai para `docs/extracted/<nome>/` (também não versionada,
pois é regerável). Veja [../extraction.md](../extraction.md).
