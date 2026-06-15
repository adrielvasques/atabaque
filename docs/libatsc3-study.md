# libatsc3 Study Notes

## Snapshot

- Repository: `third_party/libatsc3`
- Commit: `879c7ba`
- Clone mode: shallow clone, no submodules
- Main language: C with C++ wrappers/tools
- Main build entrypoint: `third_party/libatsc3/src/makefile`
- Avoid: `src/build_linux.sh`, because it uses `sudo`, mutates `/usr/include`, and builds large optional dependencies.

## Relevant Scope

For Atabaque, the useful path is:

```text
PCAP or live capture
  -> STLTP A/324
  -> Baseband packet
  -> ALP A/330
  -> inner IP/UDP
  -> LLS on 224.0.23.60:4937
  -> SLT service discovery
  -> ROUTE/ALC SLS and objects
```

MMTP is present in the library, but it is outside the first product scope.

## Existing Tools

Important existing binaries/tests:

- `src/listener_tests/atsc3_lls_listener_test_from_stltp_pcap.cpp`
  - Reads an STLTP PCAP.
  - Uses `PcapSTLTPVirtualPHY`.
  - Decapsulates to inner UDP packets.
  - Filters LLS at `224.0.23.60:4937`.
  - Dumps parsed LLS/SLT.

- `src/tools/atsc3_alc_listener_mde_writer_from_stltp_pcap.cpp`
  - Reads an STLTP PCAP.
  - Parses LLS/SLT.
  - Auto-discovers ROUTE services from `BroadcastSvcSignaling`.
  - Reassembles ROUTE/ALC objects and SLS metadata.

- `src/listener_tests/atsc3_stltp_alp_listener_reflector_test_all_plps_from_stltp_pcap.cpp`
  - Reads STLTP PCAP.
  - Extracts all PLPs.
  - Reflects decapsulated ALP/IP packets to a pcap injection device.

## Core Entry Points

STLTP PCAP reader:

- `src/phy/virtual/PcapSTLTPVirtualPHY.h`
- `src/phy/virtual/PcapSTLTPVirtualPHY.cpp`

Useful methods:

- `atsc3_pcap_replay_open_file(filename)`
- `atsc3_pcap_thread_run()`
- `is_pcap_replay_running()`
- `atsc3_pcap_thread_stop()`
- `atsc3_pcap_stltp_listen_ip_port_plp(ip, port, plp)`
- `setRxUdpPacketProcessCallback(callback)`
- `get_atsc3_stltp_depacketizer_context()`

STLTP decapsulation:

- `src/atsc3_stltp_depacketizer.h`
- `src/atsc3_stltp_depacketizer.c`
- `src/atsc3_stltp_depacketizer_context.h`
- `src/atsc3_stltp_parser.c`
- `src/atsc3_stltp_types.h`

The decapsulator exposes callbacks for:

- ALP/baseband packet collections
- preamble packets
- timing management packets
- pcap-device reflection

## LLS

Constants:

- LLS multicast IP: `224.0.23.60`
- LLS UDP port: `4937`
- Defined as `LLS_DST_ADDR` and `LLS_DST_PORT` in `src/atsc3_lls.h`

Files:

- `src/atsc3_lls.c`
- `src/atsc3_lls.h`
- `src/atsc3_lls_types.h`
- `src/atsc3_lls_slt_parser.c`
- `src/atsc3_lls_slt_parser.h`

ATSC table IDs currently modeled:

- `SLT = 0x01`
- `RRT = 0x02`
- `SystemTime = 0x03`
- `AEAT = 0x04`
- `OnscreenMessageNotification = 0x05`
- `CertificationData = 0x06`
- `BAMT = 0x90`
- `TBSAT = 0x91`
- `SignedMultiTable = 0xFE`
- `UserDefined = 0xFF`

Brazilian TV 3.0 LLS extensions are currently modeled minimally:

- `BAMT = 0x90`
- `TBSAT = 0x91`

The current implementation recognizes the IDs, keeps the raw XML payload, caches the latest table in `lls_slt_monitor_t`, and exposes dispatcher callbacks. It does not yet parse BAMT/TBSAT fields into semantic structs; that should be added after mapping sections 8.2 and 8.3 and the XML schemas.

## SLT to ROUTE

SLT fields are parsed into:

- `atsc3_lls_slt_service_t`
- `atsc3_slt_broadcast_svc_signalling_t`

Important fields:

- `service_id`
- `global_service_id`
- `major_channel_no`
- `minor_channel_no`
- `service_category`
- `short_service_name`
- `sls_protocol`
- `sls_destination_ip_address`
- `sls_destination_udp_port`
- `sls_source_ip_address`

`sls_protocol == 1` means ROUTE.

The library creates ROUTE monitoring sessions with:

- `lls_slt_alc_session_find_or_create(...)`
- `lls_slt_monitor_add_lls_sls_alc_monitor(...)`

## ROUTE / SLS

Files:

- `src/atsc3_alc_rx.c`
- `src/atsc3_alc_utils.c`
- `src/atsc3_lls_alc_utils.c`
- `src/atsc3_route_sls_processor.c`
- `src/atsc3_sls_metadata_fragment_types.h`
- `src/atsc3_sls_metadata_fragment_types_parser.c`
- `src/atsc3_mime_multipart_related_parser.c`
- `src/atsc3_route_s_tsid.c`
- `src/atsc3_route_usbd.c`
- `src/atsc3_route_mpd.c`

Supported parsed SLS metadata fragment types include:

- MBMS envelope
- USBD
- S-TSID
- DASH MPD
- HELD

Brazilian SLS fragments such as BALD and PRRD are not parsed yet. The natural extension point is `atsc3_sls_metadata_fragment_types_parse_from_mime_multipart_related_instance(...)`, keyed by MIME `Content-Type` and/or `Content-Location`.

## Integration Direction

Do not expose raw libatsc3 structs directly to QML.

Recommended Atabaque wrapper:

```text
AtabaquePcapAnalyzer
  -> owns PcapSTLTPVirtualPHY
  -> receives inner UDP callback
  -> updates Qt models / emits events

LlsTableModel
ServiceModel
RouteSessionModel
SlsFragmentModel
RouteObjectModel
XmlDocumentModel
```

Keep libatsc3 as an adapter behind C++ interfaces. This allows us to add DTV+ tables/fragments without forking the external library heavily.

## Build Notes

Current local environment:

- `gcc`, `g++`, `make`: present
- `zlib`: present
- `libxml2`: present
- `libpcap`: not detected via `pkg-config`

Use the local setup script on Ubuntu:

```bash
./scripts/setup-libatsc3-ubuntu.sh
```

It installs the base native dependencies for the PCAP/STLTP/LLS/SLS path: compiler toolchain, `libpcap-dev`, `zlib1g-dev`, `libpcre2-dev`, `libssl-dev`, `libxml2-dev`, `libncurses-dev`, `libmicrohttpd-dev`, `valgrind`, and `tcl`.

Then build the minimal useful targets:

```bash
./scripts/build-libatsc3-minimal.sh
```

This intentionally avoids `src/build_linux.sh` and `make all`. The upstream scripts build optional/private pieces and point OpenSSL to `../openssl/build_ssl`; our script overrides that to use Ubuntu's `libssl-dev`.

First target should be one minimal PCAP analyzer based on:

- `PcapSTLTPVirtualPHY`
- LLS parser
- ALC/ROUTE parser

If compiling upstream tools, start with:

```text
src/listener_tests/atsc3_lls_listener_test_from_stltp_pcap
src/tools/atsc3_alc_listener_mde_writer_from_stltp_pcap
```

but expect build fixes/dependencies around `libpcap`.
