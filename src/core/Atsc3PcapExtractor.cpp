#include "core/Atsc3PcapExtractor.h"
#include "core/Logging.h"

#include <QDateTime>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QMap>
#include <QMimeDatabase>
#include <QMimeType>
#include <QProcess>
#include <QRegularExpression>
#include <QtConcurrentRun>
#include <QUrl>
#include <QXmlStreamReader>

#include <algorithm>
#include <filesystem>
#include <stdexcept>
#include <string>
#include <sys/stat.h>

extern "C" {
#include <atsc3_alc_utils.h>
#include <atsc3_listener_udp.h>
#include <atsc3_lls.h>
#include <atsc3_lls_alc_utils.h>
#include <atsc3_logging_externs.h>
#include <atsc3_pcap_type.h>
}

namespace {

Atsc3PcapExtractor* g_activeExtractor = nullptr;

QString llsTableIdHex(uint8_t tableId) {
    return QStringLiteral("0x%1").arg(
        QString::number(tableId, 16).rightJustified(2, QLatin1Char('0')).toUpper());
}

QString llsTableTypeName(uint8_t tableId) {
    switch (tableId) {
    case SLT:
        return QStringLiteral("SLT");
    case RRT:
        return QStringLiteral("RRT");
    case SystemTime:
        return QStringLiteral("SystemTime");
    case AEAT:
        return QStringLiteral("AEAT");
    case OnscreenMessageNotification:
        return QStringLiteral("OnscreenMessageNotification");
    case CertificationData:
        return QStringLiteral("CertificationData");
    case BAMT:
        return QStringLiteral("BAMT");
    case TBSAT:
        return QStringLiteral("TBSAT");
    case SignedMultiTable:
        return QStringLiteral("SignedMultiTable");
    case UserDefined:
        return QStringLiteral("UserDefined");
    default:
        return QStringLiteral("Reserved");
    }
}

QString readableFileSize(qint64 bytes) {
    if (bytes < 1024) {
        return QStringLiteral("%1 B").arg(bytes);
    }

    if (bytes < 1024 * 1024) {
        return QStringLiteral("%1 KiB").arg(QString::number(bytes / 1024.0, 'f', 1));
    }

    return QStringLiteral("%1 MiB").arg(QString::number(bytes / (1024.0 * 1024.0), 'f', 1));
}

QString xmlAttribute(const QXmlStreamAttributes& attrs, const QString& name) {
    const auto value = attrs.value(name);
    return value.isEmpty() ? QString() : value.toString();
}

bool isSignalingType(const QString& type) {
    return type.startsWith(QStringLiteral("LLS")) ||
        type.startsWith(QStringLiteral("ROUTE S-TSID")) ||
        type.startsWith(QStringLiteral("ROUTE USBD")) ||
        type.startsWith(QStringLiteral("DASH MPD")) ||
        type.startsWith(QStringLiteral("TV 3.0 BALD")) ||
        type.startsWith(QStringLiteral("MBMS/SLS")) ||
        type.startsWith(QStringLiteral("ROUTE SLS"));
}

bool isDashType(const QString& type) {
    return type.contains(QStringLiteral("DASH")) ||
        type.contains(QStringLiteral("ISOBMFF")) ||
        type == QStringLiteral("ROUTE media segment");
}

bool isLikelyNrtResource(const QString& type, const QString& relativePath) {
    const QString lowerPath = relativePath.toLower();
    return lowerPath.endsWith(QStringLiteral(".html")) ||
        lowerPath.endsWith(QStringLiteral(".htm")) ||
        lowerPath.endsWith(QStringLiteral(".js")) ||
        lowerPath.endsWith(QStringLiteral(".css")) ||
        lowerPath.endsWith(QStringLiteral(".json")) ||
        lowerPath.endsWith(QStringLiteral(".png")) ||
        lowerPath.endsWith(QStringLiteral(".jpg")) ||
        lowerPath.endsWith(QStringLiteral(".jpeg")) ||
        lowerPath.endsWith(QStringLiteral(".svg")) ||
        lowerPath.endsWith(QStringLiteral(".zip")) ||
        lowerPath.endsWith(QStringLiteral(".wasm")) ||
        type.startsWith(QStringLiteral("text/")) ||
        type.startsWith(QStringLiteral("image/")) ||
        type == QStringLiteral("application/javascript") ||
        type == QStringLiteral("application/json") ||
        type == QStringLiteral("application/zip");
}

class ScopedCurrentPath {
public:
    explicit ScopedCurrentPath(const std::filesystem::path& next)
        : previous_(std::filesystem::current_path()) {
        std::filesystem::current_path(next);
    }

    ~ScopedCurrentPath() {
        std::error_code ec;
        std::filesystem::current_path(previous_, ec);
    }

private:
    std::filesystem::path previous_;
};

} // namespace

Atsc3PcapExtractor::Atsc3PcapExtractor(QObject* parent)
    : QObject(parent) {
    connect(&extractionWatcher_, &QFutureWatcher<void>::finished,
            this, &Atsc3PcapExtractor::onExtractionFinished);
    setStatus(QStringLiteral("Pronto"));
}

Atsc3PcapExtractor::~Atsc3PcapExtractor() {
    resetLibState();
}

QString Atsc3PcapExtractor::pcapPath() const {
    return pcapPath_;
}

QString Atsc3PcapExtractor::outputDir() const {
    return outputDir_;
}

bool Atsc3PcapExtractor::exportSignalingZip(const QString& destPathOrUrl) {
    if (outputDir_.isEmpty() || !QDir(outputDir_).exists()) {
        setStatus(QStringLiteral("Falha: nenhuma sinalização para exportar"));
        return false;
    }

    QString dest = normalizeLocalPath(destPathOrUrl);
    if (dest.isEmpty()) {
        setStatus(QStringLiteral("Falha: destino inválido"));
        return false;
    }
    if (!dest.endsWith(QStringLiteral(".zip"), Qt::CaseInsensitive))
        dest += QStringLiteral(".zip");

    QFile::remove(dest); // sobrescreve um zip anterior

    // Roda dentro da pasta da execução para preservar caminhos relativos.
    QProcess proc;
    proc.setWorkingDirectory(outputDir_);
    proc.start(QStringLiteral("zip"),
               { QStringLiteral("-r"), QStringLiteral("-q"), dest, QStringLiteral(".") });
    if (!proc.waitForStarted(3000)) {
        setStatus(QStringLiteral("Falha: utilitário 'zip' não encontrado"));
        return false;
    }
    proc.waitForFinished(-1);
    if (proc.exitStatus() != QProcess::NormalExit || proc.exitCode() != 0) {
        setStatus(QStringLiteral("Falha ao compactar sinalização"));
        return false;
    }

    setStatus(QStringLiteral("Sinalização exportada: ") + QFileInfo(dest).fileName());
    return true;
}

QString Atsc3PcapExtractor::defaultOutputRoot() const {
    return QDir::homePath() + QStringLiteral("/atabaque-runs");
}

QString Atsc3PcapExtractor::status() const {
    return status_;
}

bool Atsc3PcapExtractor::busy() const {
    return busy_;
}

qulonglong Atsc3PcapExtractor::packetCount() const {
    return packetCount_;
}

qulonglong Atsc3PcapExtractor::llsPacketCount() const {
    return llsPacketCount_;
}

qulonglong Atsc3PcapExtractor::sltUpdateCount() const {
    return sltUpdateCount_;
}

qulonglong Atsc3PcapExtractor::alcPacketCount() const {
    return alcPacketCount_;
}

int Atsc3PcapExtractor::llsTableCount() const {
    return llsTables_.size();
}

QStringList Atsc3PcapExtractor::llsTables() const {
    return llsTables_;
}

int Atsc3PcapExtractor::artifactCount() const {
    return artifacts_.size();
}

QStringList Atsc3PcapExtractor::artifactTypeSummary() const {
    return artifactTypeSummary_;
}

QStringList Atsc3PcapExtractor::artifacts() const {
    return artifacts_;
}

QStringList Atsc3PcapExtractor::pcapSummary() const {
    return pcapSummary_;
}

QStringList Atsc3PcapExtractor::ipUdpFlows() const {
    return ipUdpFlows_;
}

QStringList Atsc3PcapExtractor::signalingSummary() const {
    return signalingSummary_;
}

QStringList Atsc3PcapExtractor::slsDocuments() const {
    return slsDocuments_;
}

QStringList Atsc3PcapExtractor::routeDashSummary() const {
    return routeDashSummary_;
}

QStringList Atsc3PcapExtractor::nrtArtifacts() const {
    return nrtArtifacts_;
}

QStringList Atsc3PcapExtractor::applicationInfos() const {
    return applicationInfos_;
}

QStringList Atsc3PcapExtractor::validationIssues() const {
    return validationIssues_;
}

QStringList Atsc3PcapExtractor::llsMappedTables() const {
    return llsMappedTables_;
}

QStringList Atsc3PcapExtractor::slsMappedFragments() const {
    return slsMappedFragments_;
}

QString Atsc3PcapExtractor::signalingPayloadJson() const {
    return signalingPayloadJson_;
}

QString Atsc3PcapExtractor::captureStatus() const {
    return QStringLiteral("V1 planejado: captura IP/UDP via libpcap, LLS em 224.0.23.60:4937 e gravacao opcional em PCAP.");
}

QString Atsc3PcapExtractor::editorStatus() const {
    return QStringLiteral("V1 planejado: editor XML para LLS/SLT/SLS/USBD/S-TSID/MPD/BALD com reanalise do PCAP gerado.");
}

QString Atsc3PcapExtractor::parserStatus() const {
    return QStringLiteral("Ativo na analise offline: classifica sinalizacao, DASH, NRT e aplicacoes sinalizadas por BALD.");
}

void Atsc3PcapExtractor::clear() {
    resetLibState();

    pcapPath_.clear();
    outputDir_.clear();
    llsTables_.clear();
    llsTableKeys_.clear();
    artifactTypeSummary_.clear();
    artifacts_.clear();
    pcapSummary_.clear();
    ipUdpFlows_.clear();
    signalingSummary_.clear();
    slsDocuments_.clear();
    routeDashSummary_.clear();
    nrtArtifacts_.clear();
    applicationInfos_.clear();
    validationIssues_.clear();
    llsMappedTables_.clear();
    slsMappedFragments_.clear();
    signalingPayloadJson_.clear();
    udpFlowPacketCounts_.clear();
    routeFlowPacketCounts_.clear();
    packetCount_ = 0;
    llsPacketCount_ = 0;
    sltUpdateCount_ = 0;
    alcPacketCount_ = 0;
    monitoredRouteServices_.clear();

    emit pcapPathChanged();
    emit outputDirChanged();
    emit statsChanged();
    emit llsTablesChanged();
    emit artifactsChanged();
    emit analysisChanged();
    setStatus(QStringLiteral("Pronto"));
}

void Atsc3PcapExtractor::emitStage(int index, const QString& label) {
    emit stageChanged(index, label);
}

void Atsc3PcapExtractor::processPcap(const QString& pcapPathOrUrl, const QString& outputRoot) {
    if (busy_) {
        setStatus(QStringLiteral("Ja existe uma extracao em andamento"));
        return;
    }

    const QString requestedPcapPath = normalizeLocalPath(pcapPathOrUrl);
    if (requestedPcapPath.isEmpty() || !QFileInfo::exists(requestedPcapPath)) {
        setStatus(QStringLiteral("PCAP invalido ou inexistente"));
        return;
    }
    const QString localPcapPath = QFileInfo(requestedPcapPath).absoluteFilePath();

    setBusy(true);
    clear();
    setBusy(true);

    pcapPath_ = localPcapPath;
    outputDir_ = createRunDirectory(outputRoot, localPcapPath);
    emit pcapPathChanged();
    emit outputDirChanged();

    ATB_LOG_INFO() << "extração (async) pcap=" << localPcapPath << "saída=" << outputDir_;

    extractionError_.clear();
    emitStage(0, QStringLiteral("Abrindo PCAP"));

    // GUI: roda numa worker thread; resultados aplicados em onExtractionFinished.
    runningAsync_ = true;
    const QString path = localPcapPath;
    extractionWatcher_.setFuture(QtConcurrent::run([this, path]() { runExtraction(path); }));
}

// Caminho sincrono (modo headless / CLI): bloqueia ate concluir.
void Atsc3PcapExtractor::processPcapBlocking(const QString& pcapPathOrUrl, const QString& outputRoot) {
    if (busy_) {
        setStatus(QStringLiteral("Ja existe uma extracao em andamento"));
        return;
    }

    const QString requestedPcapPath = normalizeLocalPath(pcapPathOrUrl);
    if (requestedPcapPath.isEmpty() || !QFileInfo::exists(requestedPcapPath)) {
        setStatus(QStringLiteral("PCAP invalido ou inexistente"));
        return;
    }
    const QString localPcapPath = QFileInfo(requestedPcapPath).absoluteFilePath();

    setBusy(true);
    clear();
    setBusy(true);

    pcapPath_ = localPcapPath;
    outputDir_ = createRunDirectory(outputRoot, localPcapPath);
    emit pcapPathChanged();
    emit outputDirChanged();

    ATB_LOG_INFO() << "extração (headless) pcap=" << localPcapPath << "saída=" << outputDir_;

    extractionError_.clear();
    runningAsync_ = false;
    runExtraction(localPcapPath);
    onExtractionFinished();
}

void Atsc3PcapExtractor::runExtraction(const QString& localPcapPath) {
    try {
        configureLibLogging();
        resetLibState();

        QDir().mkpath(outputDir_);
        ScopedCurrentPath scopedPath(outputDir_.toStdString());

#ifndef _WIN32
        mkdir("route", 0777);
#else
        mkdir("route");
#endif

        llsSltMonitor_ = lls_slt_monitor_create();
        alcArguments_ = static_cast<atsc3_alc_arguments_t*>(calloc(1, sizeof(atsc3_alc_arguments_t)));
        alcSession_ = atsc3_open_alc_session(alcArguments_);

        g_activeExtractor = this;
        emitStage(1, QStringLiteral("Lendo pacotes (LLS/ROUTE)"));

        atsc3_pcap_replay_context_t* replayContext =
            atsc3_pcap_replay_open_filename(localPcapPath.toUtf8().constData());

        if (!replayContext) {
            throw std::runtime_error("atsc3_pcap_replay_open_filename retornou NULL");
        }

        replayContext->ATSC3_PCAP_TYPE_INFO_ENABLE_PCAP_READ_PACKET_COUNT_LOGGING = false;

        while ((replayContext = atsc3_pcap_replay_iterate_packet(replayContext))) {
            processPacket(replayContext->atsc3_pcap_packet_instance.current_pcap_packet);
            packetCount_++;

            if ((packetCount_ % 5000) == 0) {
                emit packetProgress(packetCount_);
            }
        }

        atsc3_pcap_replay_free(&replayContext);
        g_activeExtractor = nullptr;

        emitStage(2, QStringLiteral("Reconstruindo artefatos ROUTE/SLS"));
        refreshArtifacts();
        extractionError_.clear();
    } catch (const std::exception& ex) {
        g_activeExtractor = nullptr;
        extractionError_ = QString::fromUtf8(ex.what());
    }
}

void Atsc3PcapExtractor::onExtractionFinished() {
    runningAsync_ = false;

    emit pcapPathChanged();
    emit outputDirChanged();
    emit statsChanged();
    emit llsTablesChanged();
    emit artifactsChanged();
    emit analysisChanged();

    if (extractionError_.isEmpty()) {
        emitStage(4, QStringLiteral("Concluído"));
        setStatus(QStringLiteral("Extração Concluída"));
    } else {
        setStatus(QStringLiteral("Falha: %1").arg(extractionError_));
    }

    setBusy(false);
}

void Atsc3PcapExtractor::resetLibState() {
    if (llsSltMonitor_) {
        atsc3_lls_slt_monitor_free(&llsSltMonitor_);
        llsSltMonitor_ = nullptr;
    }

    if (alcArguments_) {
        free(alcArguments_);
        alcArguments_ = nullptr;
    }

    // libatsc3 exposes atsc3_open_alc_session(), but not a stable close helper
    // in this slice. Keep cleanup conservative for the MVP.
    alcSession_ = nullptr;
    primaryAlcMonitor_ = nullptr;
    monitoredRouteServices_.clear();
}

void Atsc3PcapExtractor::configureLibLogging() {
    _LLS_INFO_ENABLED = 0;
    _LLS_DEBUG_ENABLED = 0;
    _LLS_TRACE_ENABLED = 0;

    _LLS_SLT_PARSER_INFO_ENABLED = 0;
    _LLS_SLT_PARSER_DEBUG_ENABLED = 0;
    _LLS_SLT_PARSER_TRACE_ENABLED = 0;
    _LLS_SLT_PARSER_INFO_ROUTE_ENABLED = 0;
    _LLS_ALC_UTILS_INFO_ENABLED = 0;
    _LLS_ALC_UTILS_DEBUG_ENABLED = 0;
    _LLS_ALC_UTILS_TRACE_ENABLED = 0;

    _ROUTE_SLS_PROCESSOR_INFO_ENABLED = 0;
    _ROUTE_SLS_PROCESSOR_DEBUG_ENABLED = 0;
    _ROUTE_SLS_PROCESSOR_TRACE_ENABLED = 0;
    _ROUTE_MBMS_ENVELOPE_PARSER_INFO_ENABLED = 0;
    _ROUTE_MBMS_ENVELOPE_PARSER_DEBUG_ENABLED = 0;
    _ROUTE_MPD_PARSER_INFO_ENABLED = 0;
    _ROUTE_MPD_PARSER_DEBUG_ENABLED = 0;
    _ROUTE_S_TSID_PARSER_INFO_ENABLED = 0;
    _ROUTE_S_TSID_PARSER_DEBUG_ENABLED = 0;
    _ROUTE_USBD_PARSER_INFO_ENABLED = 0;
    _ROUTE_USBD_PARSER_DEBUG_ENABLED = 0;
    _ROUTE_DASH_UTILS_INFO_ENABLED = 0;
    _ROUTE_DASH_UTILS_DEBUG_ENABLED = 0;
    _ROUTE_DASH_UTILS_TRACE_ENABLED = 0;
    _ALC_UTILS_DEBUG_ENABLED = 0;
    _ALC_UTILS_INFO_ENABLED = 0;
    _ALC_UTILS_TRACE_ENABLED = 0;
    _ALC_UTILS_IOTRACE_ENABLED = 0;
    _ALC_RX_DEBUG_ENABLED = 0;
    _ALC_RX_TRACE_ENABLED = 0;

    _ROUTE_OBJECT_INFO_ENABLED = 0;
    _ROUTE_OBJECT_DEBUG_ENABLED = 0;
    _ROUTE_OBJECT_TRACE_ENABLED = 0;

    _SLS_ALC_FLOW_INFO_ENABLED = 0;
    _SLS_ALC_FLOW_DEBUG_ENABLED = 0;
    _SLS_ALC_FLOW_TRACE_ENABLED = 0;

    _MIME_PARSER_INFO_ENABLED = 0;
    _MIME_PARSER_DEBUG_ENABLED = 0;
    _MIME_PARSER_TRACE_ENABLED = 0;
}

void Atsc3PcapExtractor::processPacket(block_t* rawPacket) {
    udp_packet_t* udpPacket = udp_packet_process_from_raw_ethernet_block_t(rawPacket);
    if (!udpPacket) {
        return;
    }

    recordUdpFlow(udpPacket, false);

    if (udpPacket->udp_flow.dst_ip_addr == LLS_DST_ADDR &&
        udpPacket->udp_flow.dst_port == LLS_DST_PORT) {
        processLlsPacket(udpPacket);
        udp_packet_free(&udpPacket);
        return;
    }

    processAlcPacket(udpPacket);
    udp_packet_free(&udpPacket);
}

void Atsc3PcapExtractor::processLlsPacket(udp_packet_t* udpPacket) {
    llsPacketCount_++;

    block_t* llsBlockForCatalog = block_Duplicate(udpPacket->data);
    if (llsBlockForCatalog) {
        block_Rewind(llsBlockForCatalog);
        atsc3_lls_table_t* catalogLlsTable = __lls_table_create(llsBlockForCatalog);
        recordLlsTable(catalogLlsTable);
        lls_table_free(&catalogLlsTable);
        block_Destroy(&llsBlockForCatalog);
    }

    atsc3_lls_table_t* originalLlsTable =
        lls_table_create_or_update_from_lls_slt_monitor(llsSltMonitor_, udpPacket->data);

    atsc3_lls_table_t* sltTable =
        atsc3_lls_table_find_type_if_signedMultiTable(originalLlsTable, SLT);

    if (!sltTable || sltTable->lls_table_id != SLT) {
        return;
    }

    sltUpdateCount_++;

    for (int i = 0; i < sltTable->slt_table.atsc3_lls_slt_service_v.count; i++) {
        atsc3_lls_slt_service_t* service =
            sltTable->slt_table.atsc3_lls_slt_service_v.data[i];

        if (!service || monitoredRouteServices_.contains(service->service_id)) {
            continue;
        }

        if (service->atsc3_slt_broadcast_svc_signalling_v.count &&
            service->atsc3_slt_broadcast_svc_signalling_v.data[0]->sls_protocol == SLS_PROTOCOL_ROUTE) {
            lls_sls_alc_monitor_t* monitor = lls_sls_alc_monitor_create();
            monitor->atsc3_lls_sls_alc_on_metadata_fragments_updated_callback =
                &Atsc3PcapExtractor::onMetadataFragmentsUpdated;

            lls_slt_service_id_t* serviceId =
                lls_slt_service_id_new_from_atsc3_lls_slt_service(service);
            lls_slt_monitor_add_lls_slt_service_id(llsSltMonitor_, serviceId);

            lls_sls_alc_session_t* alcSession =
                lls_slt_alc_session_find_from_service_id(llsSltMonitor_, service->service_id);

            monitor->lls_alc_session = alcSession;
            monitor->atsc3_lls_slt_service = service;
            monitor->lls_sls_monitor_output_buffer_mode.file_dump_enabled = true;

            lls_slt_monitor_add_lls_sls_alc_monitor(llsSltMonitor_, monitor);

            if (!primaryAlcMonitor_) {
                llsSltMonitor_->lls_sls_alc_monitor = monitor;
                primaryAlcMonitor_ = monitor;
            }

            monitoredRouteServices_.insert(service->service_id);
        }
    }
}

void Atsc3PcapExtractor::recordLlsTable(atsc3_lls_table_t* table) {
    if (!table) {
        return;
    }

    if (table->lls_table_id == SignedMultiTable) {
        for (int i = 0; i < table->signed_multi_table.atsc3_signed_multi_table_lls_payload_v.count; i++) {
            atsc3_signed_multi_table_lls_payload_t* payload =
                table->signed_multi_table.atsc3_signed_multi_table_lls_payload_v.data[i];
            if (payload && payload->lls_table) {
                recordLlsTable(payload->lls_table);
            }
        }
    }

    const QString key = QStringLiteral("%1:%2:%3:%4")
        .arg(table->lls_table_id)
        .arg(table->lls_group_id)
        .arg(table->group_count_minus1)
        .arg(table->lls_table_version);

    if (llsTableKeys_.contains(key)) {
        return;
    }
    llsTableKeys_.insert(key);

    const QString typeName = llsTableTypeName(table->lls_table_id);
    const QString tableId = llsTableIdHex(table->lls_table_id);
    const uint32_t xmlSize = table->raw_xml.xml_payload_size;
    QString savedFile;

    if (!outputDir_.isEmpty() && table->raw_xml.xml_payload && xmlSize > 0) {
        QDir runDir(outputDir_);
        runDir.mkpath(QStringLiteral("lls"));

        const QString fileName = QStringLiteral("table-%1-%2-group-%3-version-%4.xml")
            .arg(tableId)
            .arg(typeName)
            .arg(table->lls_group_id, 3, 10, QLatin1Char('0'))
            .arg(table->lls_table_version, 3, 10, QLatin1Char('0'));
        const QString relativePath = QStringLiteral("lls/%1").arg(fileName);

        QFile file(runDir.filePath(relativePath));
        if (file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
            file.write(reinterpret_cast<const char*>(table->raw_xml.xml_payload), static_cast<qint64>(xmlSize));
            savedFile = relativePath;
        }
    }

    QString label = QStringLiteral("%1 (%2) grupo=%3/%4 versao=%5 xml=%6 bytes")
        .arg(typeName)
        .arg(tableId)
        .arg(table->lls_group_id)
        .arg(table->group_count_minus1 + 1)
        .arg(table->lls_table_version)
        .arg(xmlSize);

    if (!savedFile.isEmpty()) {
        label += QStringLiteral(" -> %1").arg(savedFile);
    }

    llsTables_.append(label);
    if (!runningAsync_)
        emit llsTablesChanged();
}

void Atsc3PcapExtractor::processAlcPacket(udp_packet_t* udpPacket) {
    lls_sls_alc_monitor_t* matchingMonitor =
        atsc3_lls_sls_alc_monitor_find_from_udp_packet(
            llsSltMonitor_,
            udpPacket->udp_flow.src_ip_addr,
            udpPacket->udp_flow.dst_ip_addr,
            udpPacket->udp_flow.dst_port);

    if (!matchingMonitor) {
        return;
    }

    recordUdpFlow(udpPacket, true);

    lls_sls_alc_session_t* matchingSession =
        lls_slt_alc_session_find_from_udp_packet(
            llsSltMonitor_,
            udpPacket->udp_flow.src_ip_addr,
            udpPacket->udp_flow.dst_ip_addr,
            udpPacket->udp_flow.dst_port);

    if (!matchingSession) {
        return;
    }

    atsc3_alc_packet_t* alcPacket = nullptr;
    int retval = alc_rx_analyze_packet_a331_compliant(
        reinterpret_cast<char*>(block_Get(udpPacket->data)),
        block_Remaining_size(udpPacket->data),
        &alcPacket);

    if (retval != 0) {
        alc_packet_free(&alcPacket);
        return;
    }

    atsc3_alc_packet_check_monitor_flow_for_toi_wraparound_discontinuity(
        alcPacket,
        matchingMonitor);

    atsc3_route_object_t* routeObject =
        atsc3_alc_persist_route_object_lct_packet_received_for_lls_sls_alc_monitor_all_flows(
            alcPacket,
            matchingMonitor);

    if (routeObject) {
        atsc3_alc_packet_persist_to_toi_resource_process_sls_mbms_and_emit_callback(
            &udpPacket->udp_flow,
            alcPacket,
            matchingMonitor,
            routeObject);
        alcPacketCount_++;
    }

    alc_packet_free(&alcPacket);
}

void Atsc3PcapExtractor::recordUdpFlow(udp_packet_t* udpPacket, bool routeFlow) {
    if (!udpPacket) {
        return;
    }

    const QString key = QStringLiteral("%1 -> %2")
        .arg(formatUdpEndpoint(udpPacket->udp_flow.src_ip_addr, udpPacket->udp_flow.src_port),
             formatUdpEndpoint(udpPacket->udp_flow.dst_ip_addr, udpPacket->udp_flow.dst_port));

    if (routeFlow) {
        routeFlowPacketCounts_[key]++;
    } else {
        udpFlowPacketCounts_[key]++;
    }
}

void Atsc3PcapExtractor::addFlowsFromUpdatedMetadata(lls_sls_alc_monitor_t* monitor) {
    if (!monitor || !monitor->atsc3_sls_metadata_fragments ||
        !monitor->atsc3_sls_metadata_fragments->atsc3_route_s_tsid) {
        return;
    }

    lls_sls_alc_add_additional_ip_flows_from_route_s_tsid(
        llsSltMonitor_,
        monitor,
        monitor->atsc3_sls_metadata_fragments->atsc3_route_s_tsid);
}

void Atsc3PcapExtractor::refreshArtifacts() {
    artifacts_.clear();
    artifactTypeSummary_.clear();
    QMap<QString, int> typeCounts;

    QDirIterator it(outputDir_, QDir::Files, QDirIterator::Subdirectories);
    while (it.hasNext()) {
        const QString path = it.next();
        const QString relativePath = QDir(outputDir_).relativeFilePath(path);
        const QString type = classifyArtifact(relativePath, path);
        typeCounts[type]++;

        const QString size = readableFileSize(QFileInfo(path).size());
        artifacts_.append(QStringLiteral("%1 | %2 | %3").arg(type, relativePath, size));
    }

    artifacts_.sort(Qt::CaseInsensitive);

    for (auto it = typeCounts.cbegin(); it != typeCounts.cend(); ++it) {
        artifactTypeSummary_.append(QStringLiteral("%1: %2").arg(it.key()).arg(it.value()));
    }

    emitStage(3, QStringLiteral("Catalogando sinalização"));
    refreshDerivedAnalysis();
    if (!runningAsync_)
        emit artifactsChanged();
}

void Atsc3PcapExtractor::refreshDerivedAnalysis() {
    pcapSummary_.clear();
    ipUdpFlows_.clear();
    signalingSummary_.clear();
    slsDocuments_.clear();
    routeDashSummary_.clear();
    nrtArtifacts_.clear();
    applicationInfos_.clear();
    validationIssues_.clear();
    llsMappedTables_.clear();
    slsMappedFragments_.clear();
    signalingPayloadJson_.clear();

    QJsonArray llsPayloadsJson;
    QJsonArray slsFragmentsJson;

    pcapSummary_.append(QStringLiteral("Arquivo: %1").arg(
        pcapPath_.isEmpty() ? QStringLiteral("(nenhum)") : QFileInfo(pcapPath_).fileName()));
    pcapSummary_.append(QStringLiteral("Saida: %1").arg(
        outputDir_.isEmpty() ? QStringLiteral("(nao gerada)") : outputDir_));
    pcapSummary_.append(QStringLiteral("Pacotes processados: %1").arg(packetCount_));
    pcapSummary_.append(QStringLiteral("Pacotes LLS: %1").arg(llsPacketCount_));
    pcapSummary_.append(QStringLiteral("SLT updates: %1").arg(sltUpdateCount_));
    pcapSummary_.append(QStringLiteral("Pacotes ALC/ROUTE aceitos: %1").arg(alcPacketCount_));
    pcapSummary_.append(QStringLiteral("Tabelas LLS unicas: %1").arg(llsTables_.size()));
    pcapSummary_.append(QStringLiteral("Artefatos extraidos: %1").arg(artifacts_.size()));

    QList<QPair<QString, qulonglong>> flowRows;
    for (auto it = udpFlowPacketCounts_.cbegin(); it != udpFlowPacketCounts_.cend(); ++it) {
        flowRows.append(qMakePair(it.key(), it.value()));
    }
    std::sort(flowRows.begin(), flowRows.end(), [](const auto& left, const auto& right) {
        return left.second > right.second;
    });

    const int flowLimit = 250;
    for (int i = 0; i < flowRows.size() && i < flowLimit; ++i) {
        const bool isLls = flowRows[i].first.endsWith(QStringLiteral("224.0.23.60:4937"));
        ipUdpFlows_.append(QStringLiteral("%1%2 | %3 pacotes")
            .arg(isLls ? QStringLiteral("LLS | ") : QString(), flowRows[i].first)
            .arg(flowRows[i].second));
    }
    if (flowRows.size() > flowLimit) {
        ipUdpFlows_.append(QStringLiteral("... %1 fluxos omitidos").arg(flowRows.size() - flowLimit));
    }

    QList<QPair<QString, qulonglong>> routeRows;
    for (auto it = routeFlowPacketCounts_.cbegin(); it != routeFlowPacketCounts_.cend(); ++it) {
        routeRows.append(qMakePair(it.key(), it.value()));
    }
    std::sort(routeRows.begin(), routeRows.end(), [](const auto& left, const auto& right) {
        return left.second > right.second;
    });
    for (int i = 0; i < routeRows.size() && i < flowLimit; ++i) {
        routeDashSummary_.append(QStringLiteral("ROUTE flow | %1 | %2 pacotes")
            .arg(routeRows[i].first)
            .arg(routeRows[i].second));
    }

    signalingSummary_.append(QStringLiteral("LLS: %1 tabelas unicas").arg(llsTables_.size()));
    signalingSummary_.append(QStringLiteral("SLS/ROUTE: %1 updates de SLT, %2 pacotes ALC aceitos")
        .arg(sltUpdateCount_)
        .arg(alcPacketCount_));
    for (const QString& line : artifactTypeSummary_) {
        if (isSignalingType(line.section(QLatin1Char(':'), 0, 0))) {
            signalingSummary_.append(line);
        }
    }

    int mpdCount = 0;
    int initSegmentCount = 0;
    int mediaSegmentCount = 0;
    int baldCount = 0;
    int stsidCount = 0;
    int usbdCount = 0;
    int routeObjectCount = 0;
    int nrtCount = 0;

    QDirIterator it(outputDir_, QDir::Files, QDirIterator::Subdirectories);
    while (it.hasNext()) {
        const QString absolutePath = it.next();
        const QString relativePath = QDir(outputDir_).relativeFilePath(absolutePath);
        const QString type = classifyArtifact(relativePath, absolutePath);
        const QString size = readableFileSize(QFileInfo(absolutePath).size());
        const QString line = QStringLiteral("%1 | %2 | %3").arg(type, relativePath, size);

        if (relativePath.startsWith(QStringLiteral("lls/table-0x"), Qt::CaseInsensitive)) {
            static const QRegularExpression llsFilePattern(
                QStringLiteral(R"(lls/table-0x([0-9A-Fa-f]{2})-[^-]+-group-([0-9]+)-version-([0-9]+)\.xml)"));
            const QRegularExpressionMatch match = llsFilePattern.match(relativePath);
            if (match.hasMatch()) {
                bool ok = false;
                const uint8_t tableId = static_cast<uint8_t>(match.captured(1).toUInt(&ok, 16));
                if (ok) {
                    QFile xmlFile(absolutePath);
                    QString xmlPayload;
                    if (xmlFile.open(QIODevice::ReadOnly)) {
                        xmlPayload = QString::fromUtf8(xmlFile.readAll());
                    }

                    const QString payloadName = llsPayloadName(tableId);
                    const QString description = llsPayloadDescription(tableId);
                    const QString mappedLine = QStringLiteral("%1 | table_id=0x%2 | group=%3 | version=%4 | %5")
                        .arg(payloadName)
                        .arg(QString::number(tableId, 16).rightJustified(2, QLatin1Char('0')).toUpper())
                        .arg(match.captured(2))
                        .arg(match.captured(3))
                        .arg(relativePath);
                    llsMappedTables_.append(mappedLine);

                    QJsonObject payload;
                    payload.insert(QStringLiteral("serviceContextId"), serviceContextIdForPath(relativePath));
                    payload.insert(QStringLiteral("family"), QStringLiteral("lls"));
                    payload.insert(QStringLiteral("name"), payloadName);
                    payload.insert(QStringLiteral("description"), description);
                    payload.insert(QStringLiteral("tableId"), QStringLiteral("0x%1").arg(QString::number(tableId, 16).rightJustified(2, QLatin1Char('0')).toUpper()));
                    payload.insert(QStringLiteral("llsGroupId"), match.captured(2).toInt());
                    payload.insert(QStringLiteral("llsTableVersion"), match.captured(3).toInt());
                    payload.insert(QStringLiteral("path"), relativePath);
                    payload.insert(QStringLiteral("xmlPayload"), xmlPayload);
                    llsPayloadsJson.append(payload);
                }
            }
        }

        const QString fragmentName = slsFragmentName(relativePath, absolutePath);
        if (!fragmentName.isEmpty()) {
            QFile xmlFile(absolutePath);
            QString xmlPayload;
            if (xmlFile.open(QIODevice::ReadOnly)) {
                xmlPayload = QString::fromUtf8(xmlFile.readAll());
            }

            const QString description = slsFragmentDescription(fragmentName);
            slsMappedFragments_.append(QStringLiteral("%1 | serviceContextId=%2 | %3")
                .arg(fragmentName, serviceContextIdForPath(relativePath), relativePath));

            QJsonObject fragment;
            fragment.insert(QStringLiteral("serviceContextId"), serviceContextIdForPath(relativePath));
            fragment.insert(QStringLiteral("family"), QStringLiteral("sls"));
            fragment.insert(QStringLiteral("name"), fragmentName);
            fragment.insert(QStringLiteral("description"), description);
            fragment.insert(QStringLiteral("path"), relativePath);
            fragment.insert(QStringLiteral("xmlPayload"), xmlPayload);
            slsFragmentsJson.append(fragment);
        }

        if (type == QStringLiteral("DASH MPD")) {
            mpdCount++;
            routeDashSummary_.append(summarizeMpd(relativePath, absolutePath));
            slsDocuments_.append(QStringLiteral("MPD | %1 | %2").arg(relativePath, describeXmlRoot(absolutePath)));
            continue;
        }

        if (type == QStringLiteral("ROUTE S-TSID")) {
            stsidCount++;
            routeDashSummary_.append(summarizeStsid(relativePath, absolutePath));
            slsDocuments_.append(QStringLiteral("S-TSID | %1 | %2").arg(relativePath, describeXmlRoot(absolutePath)));
            continue;
        }

        if (type == QStringLiteral("ROUTE USBD")) {
            usbdCount++;
            slsDocuments_.append(QStringLiteral("USBD | %1 | %2").arg(relativePath, describeXmlRoot(absolutePath)));
            continue;
        }

        if (type == QStringLiteral("TV 3.0 BALD")) {
            baldCount++;
            slsDocuments_.append(QStringLiteral("BALD | %1 | %2").arg(relativePath, describeXmlRoot(absolutePath)));
            applicationInfos_.append(summarizeBald(relativePath, absolutePath));
            continue;
        }

        if (type == QStringLiteral("ISOBMFF init segment")) {
            initSegmentCount++;
            routeDashSummary_.append(line);
            continue;
        }

        if (type == QStringLiteral("ISOBMFF media segment") || type == QStringLiteral("ROUTE media segment")) {
            mediaSegmentCount++;
            routeDashSummary_.append(line);
            continue;
        }

        if (type == QStringLiteral("ROUTE object")) {
            routeObjectCount++;
            nrtArtifacts_.append(QStringLiteral("ROUTE/NRT nao classificado | %1 | %2").arg(relativePath, size));
            nrtCount++;
            continue;
        }

        if (isLikelyNrtResource(type, relativePath) && !isDashType(type) && !isSignalingType(type)) {
            nrtArtifacts_.append(line);
            nrtCount++;
        } else if (isSignalingType(type) && !type.startsWith(QStringLiteral("LLS"))) {
            slsDocuments_.append(line);
        }
    }

    routeDashSummary_.prepend(QStringLiteral("Resumo DASH: %1 MPD, %2 init segments, %3 media segments")
        .arg(mpdCount)
        .arg(initSegmentCount)
        .arg(mediaSegmentCount));
    routeDashSummary_.prepend(QStringLiteral("Resumo ROUTE: %1 fluxos monitorados, %2 objetos ROUTE genericos")
        .arg(routeFlowPacketCounts_.size())
        .arg(routeObjectCount));

    if (nrtCount == 0) {
        nrtArtifacts_.append(QStringLiteral("Nenhum artefato NRT evidente foi classificado nesta execucao."));
    }
    if (applicationInfos_.isEmpty()) {
        applicationInfos_.append(QStringLiteral("Nenhuma aplicacao sinalizada por BALD foi encontrada."));
    }

    if (llsPacketCount_ == 0) {
        validationIssues_.append(QStringLiteral("LLS ausente: nao houve pacotes em 224.0.23.60:4937."));
    }
    if (sltUpdateCount_ == 0) {
        validationIssues_.append(QStringLiteral("SLT ausente ou nao atualizada: servicos podem nao ter sido descobertos."));
    }
    if (alcPacketCount_ > 0 && stsidCount == 0) {
        validationIssues_.append(QStringLiteral("ROUTE detectado sem S-TSID reconstruido."));
    }
    if (alcPacketCount_ > 0 && mpdCount == 0) {
        validationIssues_.append(QStringLiteral("ROUTE detectado sem MPD DASH reconstruido."));
    }
    if (mpdCount > 0 && mediaSegmentCount == 0) {
        validationIssues_.append(QStringLiteral("MPD encontrado, mas nenhum media segment foi classificado."));
    }
    if (baldCount == 0 && nrtCount > 0) {
        validationIssues_.append(QStringLiteral("NRT/recursos encontrados sem BALD: listados como artefatos, nao como aplicacao."));
    }
    if (validationIssues_.isEmpty()) {
        validationIssues_.append(QStringLiteral("Nenhuma inconsistencia basica detectada na analise derivada."));
    }

    llsMappedTables_.sort(Qt::CaseInsensitive);
    slsMappedFragments_.sort(Qt::CaseInsensitive);
    slsDocuments_.sort(Qt::CaseInsensitive);
    nrtArtifacts_.sort(Qt::CaseInsensitive);

    QJsonObject root;
    root.insert(QStringLiteral("pcapPath"), pcapPath_);
    root.insert(QStringLiteral("outputDir"), outputDir_);
    root.insert(QStringLiteral("schema"), QStringLiteral("atabaque.signalingPayloads.v1"));
    root.insert(QStringLiteral("llsTables"), llsPayloadsJson);
    root.insert(QStringLiteral("slsFragments"), slsFragmentsJson);
    signalingPayloadJson_ = QString::fromUtf8(QJsonDocument(root).toJson(QJsonDocument::Indented));

    if (!outputDir_.isEmpty()) {
        QFile jsonFile(QDir(outputDir_).filePath(QStringLiteral("signaling-payloads.json")));
        if (jsonFile.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
            jsonFile.write(signalingPayloadJson_.toUtf8());
        }
    }

    if (!runningAsync_)
        emit analysisChanged();
}

QString Atsc3PcapExtractor::formatIp(uint32_t ip) const {
    return QStringLiteral("%1.%2.%3.%4")
        .arg((ip >> 24) & 0xFF)
        .arg((ip >> 16) & 0xFF)
        .arg((ip >> 8) & 0xFF)
        .arg(ip & 0xFF);
}

QString Atsc3PcapExtractor::formatUdpEndpoint(uint32_t ip, uint16_t port) const {
    return QStringLiteral("%1:%2").arg(formatIp(ip)).arg(port);
}

QString Atsc3PcapExtractor::describeXmlRoot(const QString& absolutePath) const {
    QFile file(absolutePath);
    if (!file.open(QIODevice::ReadOnly)) {
        return QStringLiteral("XML nao legivel");
    }

    QXmlStreamReader xml(&file);
    while (!xml.atEnd()) {
        xml.readNext();
        if (!xml.isStartElement()) {
            continue;
        }

        QStringList attrs;
        for (const QXmlStreamAttribute& attr : xml.attributes()) {
            const QString name = attr.name().toString();
            if (name == QStringLiteral("id") ||
                name == QStringLiteral("serviceId") ||
                name == QStringLiteral("service_id") ||
                name == QStringLiteral("type") ||
                name == QStringLiteral("appName") ||
                name == QStringLiteral("appId")) {
                attrs.append(QStringLiteral("%1=%2").arg(name, attr.value().toString()));
            }
        }

        return attrs.isEmpty()
            ? QStringLiteral("root=<%1>").arg(xml.name().toString())
            : QStringLiteral("root=<%1> %2").arg(xml.name().toString(), attrs.join(QStringLiteral(", ")));
    }

    return xml.hasError()
        ? QStringLiteral("XML invalido: %1").arg(xml.errorString())
        : QStringLiteral("XML vazio");
}

QStringList Atsc3PcapExtractor::summarizeMpd(const QString& relativePath, const QString& absolutePath) const {
    QStringList lines;
    QFile file(absolutePath);
    if (!file.open(QIODevice::ReadOnly)) {
        return {QStringLiteral("MPD | %1 | nao foi possivel ler").arg(relativePath)};
    }

    QXmlStreamReader xml(&file);
    int periodCount = 0;
    int adaptationSetCount = 0;
    int representationCount = 0;
    int segmentTemplateCount = 0;
    QString currentAdaptation;
    QString mpdHeader;

    while (!xml.atEnd()) {
        xml.readNext();
        if (!xml.isStartElement()) {
            continue;
        }

        const QString name = xml.name().toString();
        const QXmlStreamAttributes attrs = xml.attributes();
        if (name == QStringLiteral("MPD")) {
            mpdHeader = QStringLiteral("MPD | %1 | type=%2 | profiles=%3 | minBufferTime=%4")
                .arg(relativePath,
                     xmlAttribute(attrs, QStringLiteral("type")).isEmpty() ? QStringLiteral("(sem type)") : xmlAttribute(attrs, QStringLiteral("type")),
                     xmlAttribute(attrs, QStringLiteral("profiles")).isEmpty() ? QStringLiteral("(sem profiles)") : xmlAttribute(attrs, QStringLiteral("profiles")),
                     xmlAttribute(attrs, QStringLiteral("minBufferTime")).isEmpty() ? QStringLiteral("(sem minBufferTime)") : xmlAttribute(attrs, QStringLiteral("minBufferTime")));
        } else if (name == QStringLiteral("Period")) {
            periodCount++;
        } else if (name == QStringLiteral("AdaptationSet")) {
            adaptationSetCount++;
            const QString contentType = xmlAttribute(attrs, QStringLiteral("contentType"));
            const QString mimeType = xmlAttribute(attrs, QStringLiteral("mimeType"));
            const QString lang = xmlAttribute(attrs, QStringLiteral("lang"));
            currentAdaptation = QStringLiteral("%1%2%3")
                .arg(contentType.isEmpty() ? QString() : QStringLiteral("content=%1 ").arg(contentType),
                     mimeType.isEmpty() ? QString() : QStringLiteral("mime=%1 ").arg(mimeType),
                     lang.isEmpty() ? QString() : QStringLiteral("lang=%1").arg(lang)).trimmed();
        } else if (name == QStringLiteral("Representation")) {
            representationCount++;
            const QString id = xmlAttribute(attrs, QStringLiteral("id"));
            const QString codecs = xmlAttribute(attrs, QStringLiteral("codecs"));
            const QString bandwidth = xmlAttribute(attrs, QStringLiteral("bandwidth"));
            const QString width = xmlAttribute(attrs, QStringLiteral("width"));
            const QString height = xmlAttribute(attrs, QStringLiteral("height"));
            QString resolution;
            if (!width.isEmpty() && !height.isEmpty()) {
                resolution = QStringLiteral(" res=%1x%2").arg(width, height);
            }

            lines.append(QStringLiteral("Representation | %1 | %2 | codecs=%3 | bitrate=%4%5")
                .arg(id.isEmpty() ? QStringLiteral("(sem id)") : id,
                     currentAdaptation.isEmpty() ? QStringLiteral("(adaptation sem tipo)") : currentAdaptation,
                     codecs.isEmpty() ? QStringLiteral("(sem codecs)") : codecs,
                     bandwidth.isEmpty() ? QStringLiteral("(sem bandwidth)") : bandwidth,
                     resolution));
        } else if (name == QStringLiteral("SegmentTemplate")) {
            segmentTemplateCount++;
            lines.append(QStringLiteral("SegmentTemplate | init=%1 | media=%2 | timescale=%3")
                .arg(xmlAttribute(attrs, QStringLiteral("initialization")).isEmpty() ? QStringLiteral("(sem init)") : xmlAttribute(attrs, QStringLiteral("initialization")),
                     xmlAttribute(attrs, QStringLiteral("media")).isEmpty() ? QStringLiteral("(sem media)") : xmlAttribute(attrs, QStringLiteral("media")),
                     xmlAttribute(attrs, QStringLiteral("timescale")).isEmpty() ? QStringLiteral("(sem timescale)") : xmlAttribute(attrs, QStringLiteral("timescale"))));
        }
    }

    if (mpdHeader.isEmpty()) {
        mpdHeader = QStringLiteral("MPD | %1 | XML sem raiz MPD").arg(relativePath);
    }
    lines.prepend(QStringLiteral("MPD estrutura | periodos=%1 | adaptationSets=%2 | representations=%3 | segmentTemplates=%4")
        .arg(periodCount)
        .arg(adaptationSetCount)
        .arg(representationCount)
        .arg(segmentTemplateCount));
    lines.prepend(mpdHeader);

    if (xml.hasError()) {
        lines.append(QStringLiteral("MPD XML invalido | %1").arg(xml.errorString()));
    }
    return lines;
}

QStringList Atsc3PcapExtractor::summarizeBald(const QString& relativePath, const QString& absolutePath) const {
    QStringList lines;
    QFile file(absolutePath);
    if (!file.open(QIODevice::ReadOnly)) {
        return {QStringLiteral("BALD | %1 | nao foi possivel ler").arg(relativePath)};
    }

    QXmlStreamReader xml(&file);
    while (!xml.atEnd()) {
        xml.readNext();
        if (!xml.isStartElement() || xml.name() != QStringLiteral("EntryPackage")) {
            continue;
        }

        const QXmlStreamAttributes attrs = xml.attributes();
        const QString appName = xmlAttribute(attrs, QStringLiteral("appName"));
        const QString appId = xmlAttribute(attrs, QStringLiteral("appId"));
        const QString appType = xmlAttribute(attrs, QStringLiteral("appType"));
        const QString controlCode = xmlAttribute(attrs, QStringLiteral("controlCode"));
        const QString bbandEntry = xmlAttribute(attrs, QStringLiteral("bbandEntryPointUrl"));
        const QString bcastPackage = xmlAttribute(attrs, QStringLiteral("bcastEntryPackageUrl"));
        lines.append(QStringLiteral("%1 | appId=%2 | tipo=%3 | controle=%4 | status=sinalizada | origem=%5 | broadband=%6 | broadcast=%7")
            .arg(appName.isEmpty() ? QStringLiteral("(sem appName)") : appName,
                 appId.isEmpty() ? QStringLiteral("(sem appId)") : appId,
                 appType.isEmpty() ? QStringLiteral("(sem appType)") : appType,
                 controlCode.isEmpty() ? QStringLiteral("(sem controlCode)") : controlCode,
                 relativePath,
                 bbandEntry.isEmpty() ? QStringLiteral("(nao informado)") : bbandEntry,
                 bcastPackage.isEmpty() ? QStringLiteral("(nao informado)") : bcastPackage));
    }

    if (xml.hasError()) {
        lines.append(QStringLiteral("BALD XML invalido | %1 | %2").arg(relativePath, xml.errorString()));
    }
    if (lines.isEmpty()) {
        lines.append(QStringLiteral("BALD | %1 | sem EntryPackage").arg(relativePath));
    }

    return lines;
}

QStringList Atsc3PcapExtractor::summarizeStsid(const QString& relativePath, const QString& absolutePath) const {
    QStringList lines;
    QFile file(absolutePath);
    if (!file.open(QIODevice::ReadOnly)) {
        return {QStringLiteral("S-TSID | %1 | nao foi possivel ler").arg(relativePath)};
    }

    QXmlStreamReader xml(&file);
    int rsCount = 0;
    int lsCount = 0;
    int fdtFileCount = 0;

    while (!xml.atEnd()) {
        xml.readNext();
        if (!xml.isStartElement()) {
            continue;
        }

        const QString name = xml.name().toString();
        const QXmlStreamAttributes attrs = xml.attributes();
        if (name == QStringLiteral("RS")) {
            rsCount++;
            lines.append(QStringLiteral("S-TSID RS | %1 -> %2:%3")
                .arg(xmlAttribute(attrs, QStringLiteral("sIpAddr")).isEmpty() ? QStringLiteral("(src ?)") : xmlAttribute(attrs, QStringLiteral("sIpAddr")),
                     xmlAttribute(attrs, QStringLiteral("dIpAddr")).isEmpty() ? QStringLiteral("(dst ?)") : xmlAttribute(attrs, QStringLiteral("dIpAddr")),
                     xmlAttribute(attrs, QStringLiteral("dPort")).isEmpty() ? QStringLiteral("(port ?)") : xmlAttribute(attrs, QStringLiteral("dPort"))));
        } else if (name == QStringLiteral("LS")) {
            lsCount++;
            lines.append(QStringLiteral("S-TSID LS | tsi=%1 | bw=%2 | start=%3")
                .arg(xmlAttribute(attrs, QStringLiteral("tsi")).isEmpty() ? QStringLiteral("(sem tsi)") : xmlAttribute(attrs, QStringLiteral("tsi")),
                     xmlAttribute(attrs, QStringLiteral("bw")).isEmpty() ? QStringLiteral("(sem bw)") : xmlAttribute(attrs, QStringLiteral("bw")),
                     xmlAttribute(attrs, QStringLiteral("startTime")).isEmpty() ? QStringLiteral("(sem start)") : xmlAttribute(attrs, QStringLiteral("startTime"))));
        } else if (name == QStringLiteral("File")) {
            fdtFileCount++;
            if (fdtFileCount <= 12) {
                lines.append(QStringLiteral("FDT File | contentLocation=%1 | TOI=%2 | type=%3 | length=%4")
                    .arg(xmlAttribute(attrs, QStringLiteral("Content-Location")).isEmpty() ? QStringLiteral("(sem Content-Location)") : xmlAttribute(attrs, QStringLiteral("Content-Location")),
                         xmlAttribute(attrs, QStringLiteral("TOI")).isEmpty() ? QStringLiteral("(sem TOI)") : xmlAttribute(attrs, QStringLiteral("TOI")),
                         xmlAttribute(attrs, QStringLiteral("Content-Type")).isEmpty() ? QStringLiteral("(sem Content-Type)") : xmlAttribute(attrs, QStringLiteral("Content-Type")),
                         xmlAttribute(attrs, QStringLiteral("Content-Length")).isEmpty() ? QStringLiteral("(sem Content-Length)") : xmlAttribute(attrs, QStringLiteral("Content-Length"))));
            }
        }
    }

    lines.prepend(QStringLiteral("S-TSID | %1 | RS=%2 | LS=%3 | FDT files=%4")
        .arg(relativePath)
        .arg(rsCount)
        .arg(lsCount)
        .arg(fdtFileCount));
    if (fdtFileCount > 12) {
        lines.append(QStringLiteral("FDT File | ... %1 entradas omitidas").arg(fdtFileCount - 12));
    }
    if (xml.hasError()) {
        lines.append(QStringLiteral("S-TSID XML invalido | %1").arg(xml.errorString()));
    }

    return lines;
}

QString Atsc3PcapExtractor::llsPayloadName(uint8_t tableId) const {
    switch (tableId) {
    case SLT:
        return QStringLiteral("slt");
    case RRT:
        return QStringLiteral("rrt");
    case AEAT:
        return QStringLiteral("aeat");
    case OnscreenMessageNotification:
        return QStringLiteral("osn");
    case CertificationData:
        return QStringLiteral("cdt");
    case BAMT:
        return QStringLiteral("bam");
    case TBSAT:
        return QStringLiteral("tbsat");
    case SystemTime:
        return QStringLiteral("systemTime");
    case SignedMultiTable:
        return QStringLiteral("signedMultiTable");
    case UserDefined:
        return QStringLiteral("userDefined");
    default:
        return QStringLiteral("reserved");
    }
}

QString Atsc3PcapExtractor::llsPayloadDescription(uint8_t tableId) const {
    switch (tableId) {
    case SLT:
        return QStringLiteral("Service List Table");
    case RRT:
        return QStringLiteral("Rating Region Table");
    case AEAT:
        return QStringLiteral("Advanced Emergency informAtion Table");
    case OnscreenMessageNotification:
        return QStringLiteral("OnscreenMessageNotification Fragment");
    case CertificationData:
        return QStringLiteral("Certification Data Table");
    case BAMT:
        return QStringLiteral("Bootstrap Application Manifest");
    case TBSAT:
        return QStringLiteral("TV 3.0 Broadcast Service Application Table");
    case SystemTime:
        return QStringLiteral("System Time Table");
    case SignedMultiTable:
        return QStringLiteral("Signed Multi Table");
    case UserDefined:
        return QStringLiteral("User Defined LLS Table");
    default:
        return QStringLiteral("Reserved LLS Table");
    }
}

QString Atsc3PcapExtractor::slsFragmentName(const QString& relativePath, const QString& absolutePath) const {
    const QString lowerPath = relativePath.toLower();
    const QString fileName = QFileInfo(relativePath).fileName().toLower();

    if (fileName == QStringLiteral("mpd.mpd") || lowerPath.endsWith(QStringLiteral(".mpd"))) {
        return QStringLiteral("mpd");
    }
    if (fileName == QStringLiteral("stsid.sls") || lowerPath.contains(QStringLiteral("stsid"))) {
        return QStringLiteral("stsid");
    }
    if (fileName == QStringLiteral("usbd.rusd") || lowerPath.contains(QStringLiteral("usbd"))) {
        return QStringLiteral("usbd");
    }
    if (fileName == QStringLiteral("bald.bald") || lowerPath.contains(QStringLiteral("bald"))) {
        return QStringLiteral("bald");
    }
    if (lowerPath.contains(QStringLiteral("apd"))) {
        return QStringLiteral("apd");
    }
    if (lowerPath.contains(QStringLiteral("dwd"))) {
        return QStringLiteral("dwd");
    }
    if (lowerPath.contains(QStringLiteral("prrd"))) {
        return QStringLiteral("prrd");
    }
    if (lowerPath.contains(QStringLiteral("sgdd"))) {
        return QStringLiteral("sgdd");
    }
    if (lowerPath.contains(QStringLiteral("sgdu"))) {
        return QStringLiteral("sgdu");
    }

    QFile file(absolutePath);
    QByteArray probe;
    if (file.open(QIODevice::ReadOnly)) {
        probe = file.read(128 * 1024).toLower();
    }

    if (probe.contains("<mpd")) {
        return QStringLiteral("mpd");
    }
    if (probe.contains("<s-tsid") || probe.contains("service-based transport session")) {
        return QStringLiteral("stsid");
    }
    if (probe.contains("<bundledescriptionroute") || probe.contains("user service bundle")) {
        return QStringLiteral("usbd");
    }
    if (probe.contains("<bald") || probe.contains("<entrypackage")) {
        return QStringLiteral("bald");
    }
    if (probe.contains("associatedproceduredescription") || probe.contains("<apd")) {
        return QStringLiteral("apd");
    }
    if (probe.contains("distributionwindowdescription") || probe.contains("<dwd")) {
        return QStringLiteral("dwd");
    }
    if (probe.contains("privacyrecordrequestdescription") || probe.contains("<prrd")) {
        return QStringLiteral("prrd");
    }
    if (probe.contains("serviceguidedeliverydescriptor") || probe.contains("<sgdd")) {
        return QStringLiteral("sgdd");
    }
    if (probe.contains("serviceguidedeliveryunit") || probe.contains("<sgdu")) {
        return QStringLiteral("sgdu");
    }

    return QString();
}

QString Atsc3PcapExtractor::slsFragmentDescription(const QString& fragmentName) const {
    if (fragmentName == QStringLiteral("apd")) {
        return QStringLiteral("Associated Procedure Description");
    }
    if (fragmentName == QStringLiteral("bald")) {
        return QStringLiteral("Broadcaster Application Location Description");
    }
    if (fragmentName == QStringLiteral("dwd")) {
        return QStringLiteral("Distribution Window Description");
    }
    if (fragmentName == QStringLiteral("mpd")) {
        return QStringLiteral("Media Presentation Description");
    }
    if (fragmentName == QStringLiteral("prrd")) {
        return QStringLiteral("Privacy Record Request Description");
    }
    if (fragmentName == QStringLiteral("sgdd")) {
        return QStringLiteral("Service Guide Delivery Descriptor");
    }
    if (fragmentName == QStringLiteral("sgdu")) {
        return QStringLiteral("Service Guide Delivery Unit");
    }
    if (fragmentName == QStringLiteral("usbd")) {
        return QStringLiteral("User Service Bundle Description / User Service Description");
    }
    if (fragmentName == QStringLiteral("stsid")) {
        return QStringLiteral("Service-based Transport Session Instance Description");
    }

    return QStringLiteral("Unknown SLS metadata fragment");
}

QString Atsc3PcapExtractor::serviceContextIdForPath(const QString& relativePath) const {
    const QString normalized = QDir::fromNativeSeparators(relativePath);
    const QStringList parts = normalized.split(QLatin1Char('/'), Qt::SkipEmptyParts);

    if (parts.isEmpty()) {
        return QStringLiteral("unknown");
    }

    if (parts[0] == QStringLiteral("lls")) {
        return QStringLiteral("global-lls");
    }

    if (parts[0] == QStringLiteral("route")) {
        if (parts.size() > 1) {
            bool ok = false;
            const int serviceId = parts[1].toInt(&ok);
            if (ok) {
                return QStringLiteral("service-%1").arg(serviceId);
            }

            static const QRegularExpression routeFlowPattern(
                QStringLiteral(R"((\d+\.\d+\.\d+\.\d+)\.(\d+)\.)"));
            const QRegularExpressionMatch match = routeFlowPattern.match(parts[1]);
            if (match.hasMatch()) {
                return QStringLiteral("route:%1:%2").arg(match.captured(1), match.captured(2));
            }
        }

        return QStringLiteral("route");
    }

    return QStringLiteral("unknown");
}

QString Atsc3PcapExtractor::classifyArtifact(const QString& relativePath, const QString& absolutePath) const {
    const QString lowerPath = relativePath.toLower();
    const QString fileName = QFileInfo(relativePath).fileName().toLower();

    if (lowerPath.startsWith(QStringLiteral("lls/table-0x01-"))) {
        return QStringLiteral("LLS SLT");
    }
    if (lowerPath.startsWith(QStringLiteral("lls/table-0x03-"))) {
        return QStringLiteral("LLS SystemTime");
    }
    if (lowerPath.startsWith(QStringLiteral("lls/table-0x90-"))) {
        return QStringLiteral("LLS BAMT");
    }
    if (lowerPath.startsWith(QStringLiteral("lls/table-0x91-"))) {
        return QStringLiteral("LLS TBSAT");
    }
    if (lowerPath.startsWith(QStringLiteral("lls/"))) {
        return QStringLiteral("LLS XML");
    }

    if (fileName == QStringLiteral("mpd.mpd")) {
        return QStringLiteral("DASH MPD");
    }
    if (fileName == QStringLiteral("stsid.sls")) {
        return QStringLiteral("ROUTE S-TSID");
    }
    if (fileName == QStringLiteral("usbd.rusd")) {
        return QStringLiteral("ROUTE USBD");
    }
    if (fileName == QStringLiteral("bald.bald")) {
        return QStringLiteral("TV 3.0 BALD");
    }
    if (fileName == QStringLiteral("envelope.xml")) {
        return QStringLiteral("MBMS/SLS envelope");
    }
    if (fileName.endsWith(QStringLiteral(".m4i"))) {
        return QStringLiteral("ISOBMFF init segment");
    }
    if (fileName.endsWith(QStringLiteral(".m4s"))) {
        return QStringLiteral("ISOBMFF media segment");
    }

    QFile file(absolutePath);
    QByteArray probe;
    if (file.open(QIODevice::ReadOnly)) {
        probe = file.read(64 * 1024);
    }

    const QString textProbe = QString::fromUtf8(probe);
    const QString lowerProbe = textProbe.toLower();

    if (lowerProbe.contains(QStringLiteral("content-type: multipart/related"))) {
        if (lowerProbe.contains(QStringLiteral("application/tv30-bald+xml")) &&
            lowerProbe.contains(QStringLiteral("application/dash+xml")) &&
            lowerProbe.contains(QStringLiteral("application/route-s-tsid+xml"))) {
            return QStringLiteral("ROUTE SLS multipart bundle");
        }

        return QStringLiteral("ROUTE multipart object");
    }

    if (lowerProbe.contains(QStringLiteral("<fdt-instance"))) {
        return QStringLiteral("ROUTE FDT instance");
    }
    if (lowerProbe.contains(QStringLiteral("<metadataenvelope"))) {
        return QStringLiteral("MBMS/SLS envelope");
    }
    if (lowerProbe.contains(QStringLiteral("<mpd"))) {
        return QStringLiteral("DASH MPD");
    }
    if (lowerProbe.contains(QStringLiteral("<s-tsid"))) {
        return QStringLiteral("ROUTE S-TSID");
    }
    if (lowerProbe.contains(QStringLiteral("<bundledescriptionroute"))) {
        return QStringLiteral("ROUTE USBD");
    }
    if (lowerProbe.contains(QStringLiteral("<bald"))) {
        return QStringLiteral("TV 3.0 BALD");
    }
    if (lowerProbe.startsWith(QStringLiteral("content-location:")) &&
        (probe.contains("styp") || probe.contains("moof") || probe.contains("mdat"))) {
        return QStringLiteral("ROUTE media segment");
    }
    if (probe.contains("ftyp") || probe.contains("styp") || probe.contains("moof")) {
        return QStringLiteral("ISOBMFF object");
    }

    const QMimeType mimeType = QMimeDatabase().mimeTypeForFile(absolutePath, QMimeDatabase::MatchContent);
    if (mimeType.isValid() && mimeType.name() != QStringLiteral("application/octet-stream")) {
        return mimeType.name();
    }

    static const QRegularExpression routeObjectPattern(
        QStringLiteral(R"(.*\d+\.\d+\.\d+\.\d+\.\d+\.\d+-\d+$)"));
    if (routeObjectPattern.match(relativePath).hasMatch()) {
        return QStringLiteral("ROUTE object");
    }

    return QStringLiteral("Arquivo extraido");
}

void Atsc3PcapExtractor::setStatus(const QString& status) {
    if (status_ == status) {
        return;
    }

    status_ = status;
    emit statusChanged();
}

void Atsc3PcapExtractor::setBusy(bool busy) {
    if (busy_ == busy) {
        return;
    }

    busy_ = busy;
    emit busyChanged();
}

QString Atsc3PcapExtractor::normalizeLocalPath(const QString& pathOrUrl) const {
    const QUrl url(pathOrUrl);
    if (url.isValid() && url.isLocalFile()) {
        return url.toLocalFile();
    }

    return pathOrUrl;
}

QString Atsc3PcapExtractor::createRunDirectory(const QString& outputRoot, const QString& pcapPath) const {
    QString root = normalizeLocalPath(outputRoot).trimmed();
    if (root.isEmpty()) {
        root = defaultOutputRoot();
    }

    const QString stamp = QDateTime::currentDateTime().toString(QStringLiteral("yyyyMMdd-hhmmss"));
    const QString baseName = QFileInfo(pcapPath).completeBaseName();
    return QDir(root).filePath(QStringLiteral("%1-%2").arg(stamp, baseName));
}

void Atsc3PcapExtractor::onMetadataFragmentsUpdated(lls_sls_alc_monitor_t* monitor) {
    if (g_activeExtractor) {
        g_activeExtractor->addFlowsFromUpdatedMetadata(monitor);
    }
}
