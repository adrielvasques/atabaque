# CLINE.md

Guia para o Cline (e qualquer assistente de IA) trabalhar neste repositório.
Estas instruções têm prioridade sobre comportamentos padrão; siga-as à risca.

> Comentários de código, docs e textos de UI estão em **português**. Mantenha
> esse padrão ao editar textos existentes.

## O que é

Atabaque Studio é um app desktop Qt6/QML para inspecionar sinalização
TV 3.0 / ATSC 3.0 a partir de capturas PCAP. Ele linka contra a `libatsc3`
(compilada do fonte) como núcleo de protocolo e percorre a cadeia:

```
PCAP -> IP/UDP -> LLS -> SLT -> SLS -> USBD/S-TSID/MPD/BALD -> ROUTE/DASH/NRT
```

## Utilitário único: scripts/atabaque.sh

Toda operação de build/execução passa por uma CLI só. **Prefira-a** aos scripts
soltos:

```bash
./scripts/atabaque.sh bootstrap        # 1ª vez: libatsc3 + Qt/deps
./scripts/atabaque.sh build            # compila (Linux) + bundle
./scripts/atabaque.sh run              # compila se preciso e abre a GUI
./scripts/atabaque.sh appimage         # gera o AppImage
./scripts/atabaque.sh windows          # cross-compile Windows (scaffold)
./scripts/atabaque.sh headless <pcap>  # extração headless (sem GUI)
./scripts/atabaque.sh extract <pdf>    # extrai PDF de norma -> Markdown
./scripts/atabaque.sh clean            # remove build/ e dist/
```

Flag global `--logs` (ou `-v`) liga os logs de desenvolvimento: exporta
`ATABAQUE_LOG=1` (use duas vezes p/ nível 2 = debug) e deixa o build verboso.
Em C++, use as macros de [../src/core/Logging.h](../src/core/Logging.h)
(`ATB_LOG_INFO()/WARN()/ERROR()/DEBUG()` com sintaxe de stream `<<`), que só
imprimem quando `ATABAQUE_LOG` está ligado.

## Como verificar mudanças

Não há suíte de testes/linter/CI. Verificação =
1. `./scripts/atabaque.sh --logs headless <pcap>` (caminho rápido, sem GUI), e
2. abrir a GUI com `./scripts/atabaque.sh run` e exercitar o fluxo.

A extração headless escreve um subdiretório por execução com `lls/`,
`route/` e `signaling-payloads.json`.

## Arquitetura (resumo)

Detalhes em [architecture.md](architecture.md). Pontos que exigem ler vários
arquivos para entender:

- O app **não** chama ferramentas externas: o CMake compila a `libatsc3` do
  fonte num archive estático e linka. A fiação está em
  [../cmake/LibAtsc3.cmake](../cmake/LibAtsc3.cmake).
- [../src/core/Atsc3PcapExtractor.h](../src/core/Atsc3PcapExtractor.h) é o
  **único** código que toca a libatsc3 (god-object: parsing, classificação de
  artefatos, sumarização de XML e análise derivada). `processPcap` roda async
  via `QFutureWatcher`; `processPcapBlocking` é o caminho síncrono do headless.
- **Pegadinha QML**: o `CMakeLists.txt` achata o alias de recurso de cada `.qml`
  para o basename — todos os tipos resolvem como `qrc:/AtabaqueStudio/<Nome>.qml`
  independente da subpasta. Ao adicionar um `.qml`: inclua em
  `ATABAQUE_QML_FILES` e referencie pelo basename, não pelo caminho.
- `Theme.qml` é um **singleton** QML (design system). Ícones via image provider
  `themeicons` (SVGs em `assets/icons/`, recoloridos em tempo de execução).

## libatsc3 (vendorizada)

[../third_party/libatsc3](../third_party/libatsc3) é uma **cópia enxuta**
(vendorizada, ~18 MB) da libatsc3 — **não é submódulo**. Contém só o necessário
para compilar o `libatsc3.o` (src/ + `android/atsc3_core/libpcre/include` +
`openssl`/`srt` headers), sem test_data/specs/instaladores. O patch
[../patches/libatsc3-tv30-lls-table-ids.patch](../patches/libatsc3-tv30-lls-table-ids.patch)
(table IDs LLS da TV 3.0 brasileira `0x90 BAMT`/`0x91 TBSAT`) **já vem aplicado**.
O commit upstream base está fixado em `bootstrap-third-party.sh` (`LIBATSC3_REF`)
para referência/fallback. Ao mexer na libatsc3, lembre que os `*.o` são ignorados
pelo git (regenerados pelo build).

## Convenções

- Documentos e diretivas ficam em `docs/`.
- PDFs de norma e extrações **não** são versionados (regeráveis / pesados);
  veja [extraction.md](extraction.md).
- Em conteúdo do projeto e mensagens de commit, **não** mencione outras marcas
  de assistente; o assistente deste projeto é o **Cline**.
