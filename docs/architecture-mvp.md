# Arquitetura do MVP Qt/libatsc3

## Decisao principal

A `libatsc3` fica como core de protocolo. A aplicacao Qt nao chama executaveis externos para extrair PCAP; ela linka contra a `libatsc3` compilada a partir do fonte e chama as funcoes diretamente.

Neste MVP, o CMake chama `scripts/build-libatsc3-core.sh`, que executa o `makefile` upstream da `libatsc3` e empacota `libatsc3.o` em `libatsc3_core.a`.

## Fluxo

```text
PCAP demuxed
  -> atsc3_pcap_replay_open_filename()
  -> atsc3_pcap_replay_iterate_packet()
  -> udp_packet_process_from_raw_ethernet_block_t()
  -> LLS:
       __lls_table_create() em copia do bloco para catalogar XML bruto
       salvar XMLs em lls/
       lls_table_create_or_update_from_lls_slt_monitor()
       atsc3_lls_table_find_type_if_signedMultiTable(..., SLT)
  -> SLS/ROUTE:
       lls_sls_alc_monitor_create()
       atsc3_lls_sls_alc_monitor_find_from_udp_packet()
       alc_rx_analyze_packet_a331_compliant()
       atsc3_alc_persist_route_object_lct_packet_received_for_lls_sls_alc_monitor_all_flows()
       atsc3_alc_packet_persist_to_toi_resource_process_sls_mbms_and_emit_callback()
  -> artefatos em disco
  -> Qt/QML
```

## Camadas

```text
src/core/Atsc3PcapExtractor
  Adaptador direto sobre libatsc3. Conhece ponteiros C, monitors e callbacks.

src/domain/Atsc3Models.h
  Tipos que representam o dominio da aplicacao: BALD, ROUTE object, summary.

src/ui/Main.qml
  UI inicial para abrir PCAP, processar, listar LLS e listar artefatos.
```

## Limite consciente do MVP

O processamento ainda roda sincronamente na thread da UI. Isso e aceitavel para validar a integracao direta com a `libatsc3`, mas o primeiro hardening deve mover `Atsc3PcapExtractor::processPcap()` para uma worker thread.

## Evolucao planejada

1. `Atsc3PcapWorker` em thread separada.
2. `QAbstractListModel` para LLS tables.
3. `QAbstractListModel` para BALD apps.
4. Parser BALD TV 3.0 com os atributos `bbandEntryPointUrl`, `bcastEntryPackageUrl`, `bcastEntryPointUrl` e `lctTSIRef`.
5. Catalogo ROUTE baseado em `Content-Location`, TSI, TOI e MIME type.
6. Editor/validador SLS XML.
7. Escritor de PCAP a partir de sinalizacao editada.
