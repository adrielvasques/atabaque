# Plano de MVP

## Escopo do MVP 0.1

1. Aplicacao desktop Qt/QML.
2. Build CMake reproduzivel em Ubuntu/Debian.
3. `libatsc3` como core compilado a partir do fonte, linkado no app.
4. Leitura de PCAP demuxed IP/UDP.
5. Parse direto de LLS/SLT via API da `libatsc3`.
6. Processamento ROUTE/ALC/SLS via API da `libatsc3`.
7. Persistencia dos artefatos extraidos em pasta por execucao.
8. Tela inicial mostrando contadores e lista de artefatos.

## Fora do MVP 0.1

- Captura ao vivo.
- Regeracao de PCAP.
- Editor visual completo de BAMT/BALD/S-TSID.
- Validacao XSD.
- Thread de processamento com cancelamento real.
- Parser TV 3.0 completo para todas as extensoes ABNT.

## Roadmap imediato

### 0.2 - Worker e modelos Qt

- Mover `Atsc3PcapExtractor::processPcap()` para worker thread.
- Criar `ArtifactListModel`.
- Criar `LlsTableModel`.
- Criar `ServiceModel`.

### 0.3 - TV 3.0 signaling

- Parsear BAMT e TBSAT como XML cru no primeiro passo.
- Parsear BALD em modelo editavel.
- Detectar apps broadband vs broadcast:
  - `bbandEntryPointUrl`
  - `bcastEntryPackageUrl`
  - `bcastEntryPointUrl`
  - `lctTSIRef`

### 0.4 - ROUTE object catalog

- Catalogar TSI/TOI.
- Extrair `Content-Location`.
- Normalizar payloads para nomes reais.
- Associar objetos ROUTE com S-TSID/FDT/BALD.

### 0.5 - Edicao e exportacao

- Editor XML com destaque.
- Validacao basica.
- Reempacotamento de SLS.
- Primeiro gerador de PCAP demuxed.
