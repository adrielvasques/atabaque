# Build, execução e empacotamento

Tudo passa pelo utilitário único [../scripts/atabaque.sh](../scripts/atabaque.sh).
Os scripts soltos em `scripts/` continuam existindo e são chamados por ele.

## Primeira vez (Ubuntu/Debian)

```bash
./scripts/atabaque.sh bootstrap
```

Isso roda, em ordem:
1. `bootstrap-third-party.sh` — clona a `libatsc3`, fixa o commit e aplica o
   patch TV 3.0 (`0x90 BAMT`, `0x91 TBSAT`).
2. `bootstrap-ubuntu-qt.sh` — instala Qt6 + dependências de build/runtime.

## Compilar e rodar (Linux)

```bash
./scripts/atabaque.sh build      # configura + compila + empacota bundle
./scripts/atabaque.sh run        # compila se preciso e abre a GUI
```

Variáveis úteis (repassadas aos scripts): `BUILD_DIR`, `BUILD_TYPE`
(default `Debug`), `JOBS`. Para compilar sem empacotar o bundle:
`SKIP_STANDALONE=1 ./scripts/atabaque.sh build`.

## Logs de desenvolvimento

A flag global `--logs` (ou `-v`) liga `ATABAQUE_LOG`:

```bash
./scripts/atabaque.sh --logs run        # GUI emitindo logs (nível 1)
./scripts/atabaque.sh --logs --logs run # nível 2 (debug)
```

No C++, use as macros de [../src/core/Logging.h](../src/core/Logging.h):
`ATB_LOG_INFO() << ...`, `ATB_LOG_WARN()`, `ATB_LOG_ERROR()`, `ATB_LOG_DEBUG()`.
Sem a variável ligada elas não imprimem nada.

## Headless (verificação rápida do backend)

```bash
./scripts/atabaque.sh headless /caminho/captura.pcap [/saida]
```

Escreve um subdiretório por execução com `lls/`, `route/` e
`signaling-payloads.json`. É a forma primária de validar mudanças de backend
sem abrir a GUI.

## AppImage

```bash
./scripts/atabaque.sh appimage
```

Gera `dist/AtabaqueStudio-x86_64.AppImage` a partir do bundle standalone. O
ícone vem de `assets/atabaque-icon.png`. Baixa o `appimagetool` na 1ª vez.

## Windows (cross-compile) — scaffold + limitações

```bash
./scripts/atabaque.sh windows
```

Hoje isso é apenas um **scaffold**: usa
[../cmake/toolchain-mingw-w64.cmake](../cmake/toolchain-mingw-w64.cmake) e
detecta/explica o que falta. **Não gera `.exe`** no estado atual.

### O que está pronto
- Toolchain file mingw-w64 e o `scripts/build-windows.sh`, que valida o ambiente
  e configura o CMake quando os pré-requisitos existem.
- O código do app já tem guardas `_WIN32` em alguns pontos (ex.: criação de
  diretórios no extractor).

### Limitações conhecidas (por que ainda não compila)

1. **Qt6 para mingw não é trivial no Linux.** Não há pacote oficial no
   Ubuntu; o caminho usual é o **MXE** (M Cross Environment), que compila
   Qt6 + zlib/pcre2/openssl/libxml2 para mingw (build longo, ~1–3h, vários GB).
   Depois aponta-se `export QT_WIN_PREFIX=.../qt6` e
   `export PATH=.../mxe/usr/bin:$PATH`.

2. **A `libatsc3` não é Windows-ready** — este é o bloqueio real:
   - O `src/makefile` upstream tem o bloco `Windows_NT` **comentado**; o
     `build-libatsc3-core.sh` assume ambiente POSIX.
   - Uso direto de POSIX sem caminho Windows ativo: `sys/socket.h`,
     `netinet/in.h`, `arpa/inet.h` (sockets BSD → precisariam de **winsock2**),
     `ncurses.h` (não existe por padrão no Windows → condicionar/remover).
   - **`libpcap` não tem equivalente no MXE**: no Windows usa-se o **Npcap SDK**
     (`wpcap`), exigindo adaptação do código de captura/replay.

   Portar a libatsc3 para mingw (shims winsock, Npcap, condicionar ncurses) é
   um trabalho à parte de algumas horas/dias — pré-requisito para o link do app.

3. **Distribuição**: após compilar, seria preciso `windeployqt` (ou copiar as
   DLLs do Qt + deps) para empacotar.

**Resumo:** montar o toolchain (item 1) é mecânico; o esforço de verdade é
portar a `libatsc3` (item 2). Enquanto isso não for feito, o alvo suportado é
**Linux (build + AppImage)**.

## Limpeza

```bash
./scripts/atabaque.sh clean   # remove build/ e dist/
```
