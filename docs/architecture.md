# Arquitetura — Atabaque Studio

Pontos importantes do projeto e da arquitetura. Para o histórico do MVP, veja
[architecture-mvp.md](architecture-mvp.md); para a libatsc3,
[libatsc3-study.md](libatsc3-study.md).

## Visão geral

App desktop Qt6/QML que inspeciona sinalização TV 3.0 / ATSC 3.0 a partir de
PCAP, usando a `libatsc3` como núcleo de protocolo. A cadeia analisada:

```
PCAP -> IP/UDP -> LLS -> SLT -> SLS -> USBD/S-TSID/MPD/BALD -> ROUTE/DASH/NRT
```

## Build system (o ponto não-óbvio)

O app **não** faz shell-out para ferramentas externas. O CMake compila a
`libatsc3` a partir de `third_party/libatsc3` num archive estático e linka.

- [cmake/LibAtsc3.cmake](../cmake/LibAtsc3.cmake) resolve as deps de sistema via
  pkg-config (libpcap, zlib, libpcre2-8, openssl, libxml-2.0, ncurses) e dispara
  [scripts/build-libatsc3-core.sh](../scripts/build-libatsc3-core.sh), que roda o
  alvo `libatsc3.o` do makefile upstream e empacota em
  `build/third_party/libatsc3/libatsc3_core.a`.
- O `CMakeLists.txt` raiz compila o app, registra o módulo QML e embute assets.

## Camadas

| Camada | Arquivo(s) | Papel |
|---|---|---|
| Núcleo libatsc3 | [src/core/Atsc3PcapExtractor.h](../src/core/Atsc3PcapExtractor.h)/.cpp | Único código que toca a libatsc3. God-object: parsing, classificação de artefatos, sumarização (MPD/BALD/S-TSID), análise derivada. Expõe tudo ao QML via `Q_PROPERTY`/`Q_INVOKABLE`. |
| Domínio | [src/domain/Atsc3Models.h](../src/domain/Atsc3Models.h) | Tipos da aplicação (BALD, ROUTE object, summaries), desacoplados das structs C. |
| XML utils | `src/core/Xml*` | `XmlTreeModel` (tree model QML) e `XmlSyntaxHighlighter`. `UiPreferences` é singleton de estado de UI. |
| UI | `src/ui/` | `Main.qml` (shell + barra de título própria), `Theme.qml` (**singleton** design system), `components/`, `pages/`. |
| Logs dev | [src/core/Logging.h](../src/core/Logging.h) | Macros `ATB_LOG_*` ligadas por `ATABAQUE_LOG`. |

### Extractor (god-object)

`Atsc3PcapExtractor` guarda os ponteiros C crus (`lls_slt_monitor_t`,
`lls_sls_alc_monitor_t`, `atsc3_alc_session_t`, …) e o callback C estático
`onMetadataFragmentsUpdated`. Dois caminhos de execução:

- `processPcap` — assíncrono via `QFutureWatcher` (usado pela GUI).
- `processPcapBlocking` — síncrono (usado pelo modo headless / CLI).

Cada execução escreve um subdiretório com `lls/` (LLS XML catalogado), `route/`
(SLS/ROUTE reconstruídos) e `signaling-payloads.json`.

## Modos de execução

`main.cpp` decide **antes** de construir o app, farejando `argv` por
`--pcap`/`-p`/`--help`/`-h`:
- **GUI** (`QGuiApplication` + QML) — modo normal.
- **Headless** (`QCoreApplication`) — caminho rápido pra verificar o backend sem
  abrir janela. Veja [build.md](build.md).

## UI: pontos a saber

- **Recursos QML achatados**: o `CMakeLists.txt` mapeia o alias de cada `.qml`
  para o basename; todos os tipos viram `qrc:/AtabaqueStudio/<Nome>.qml`. Ao
  adicionar um `.qml`, registre em `ATABAQUE_QML_FILES` e referencie pelo
  basename.
- **Theme singleton**: `Theme.qml` (via `QT_QML_SINGLETON_TYPE`) centraliza
  cores/tipografia/espaçamento — mode-aware (claro/escuro).
- **Ícones**: SVGs em `assets/icons/` servidos pelo image provider `themeicons`
  ([src/ui/ThemeIconProvider.cpp](../src/ui/ThemeIconProvider.cpp)), recoloridos
  em runtime (composição `SourceIn`). Para adicionar um ícone: SVG em
  `assets/icons/`, nome em `Theme.iconNames` e arquivo na lista
  `qt_add_resources` do `CMakeLists.txt`.
- **Janela sem moldura**: `Main.qml` usa `Qt.FramelessWindowHint` + barra de
  título própria (mover/maximizar/fechar + alças de redimensionamento).

## Módulos da UI

**Análise de PCAP** é o único totalmente implementado. **Captura**, **Editor**
e **Parser** são shells de produto (backend é trabalho futuro).
