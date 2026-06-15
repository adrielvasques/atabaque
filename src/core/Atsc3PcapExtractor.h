#pragma once

#include <QObject>
#include <QFutureWatcher>
#include <QMap>
#include <QString>
#include <QStringList>
#include <QSet>

extern "C" {
typedef struct atsc3_block block_t;
typedef struct udp_packet udp_packet_t;
typedef struct atsc3_lls_table atsc3_lls_table_t;
typedef struct lls_slt_monitor lls_slt_monitor_t;
typedef struct lls_sls_alc_monitor lls_sls_alc_monitor_t;
typedef struct atsc3_alc_arguments atsc3_alc_arguments_t;
typedef struct atsc3_alc_session atsc3_alc_session_t;
}

class Atsc3PcapExtractor : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString pcapPath READ pcapPath NOTIFY pcapPathChanged)
    Q_PROPERTY(QString outputDir READ outputDir NOTIFY outputDirChanged)
    Q_PROPERTY(QString defaultOutputRoot READ defaultOutputRoot CONSTANT)
    Q_PROPERTY(QString status READ status NOTIFY statusChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(qulonglong packetCount READ packetCount NOTIFY statsChanged)
    Q_PROPERTY(qulonglong llsPacketCount READ llsPacketCount NOTIFY statsChanged)
    Q_PROPERTY(qulonglong sltUpdateCount READ sltUpdateCount NOTIFY statsChanged)
    Q_PROPERTY(qulonglong alcPacketCount READ alcPacketCount NOTIFY statsChanged)
    Q_PROPERTY(int llsTableCount READ llsTableCount NOTIFY llsTablesChanged)
    Q_PROPERTY(QStringList llsTables READ llsTables NOTIFY llsTablesChanged)
    Q_PROPERTY(int artifactCount READ artifactCount NOTIFY artifactsChanged)
    Q_PROPERTY(QStringList artifactTypeSummary READ artifactTypeSummary NOTIFY artifactsChanged)
    Q_PROPERTY(QStringList artifacts READ artifacts NOTIFY artifactsChanged)
    Q_PROPERTY(QStringList pcapSummary READ pcapSummary NOTIFY analysisChanged)
    Q_PROPERTY(QStringList ipUdpFlows READ ipUdpFlows NOTIFY analysisChanged)
    Q_PROPERTY(QStringList signalingSummary READ signalingSummary NOTIFY analysisChanged)
    Q_PROPERTY(QStringList slsDocuments READ slsDocuments NOTIFY analysisChanged)
    Q_PROPERTY(QStringList routeDashSummary READ routeDashSummary NOTIFY analysisChanged)
    Q_PROPERTY(QStringList nrtArtifacts READ nrtArtifacts NOTIFY analysisChanged)
    Q_PROPERTY(QStringList applicationInfos READ applicationInfos NOTIFY analysisChanged)
    Q_PROPERTY(QStringList validationIssues READ validationIssues NOTIFY analysisChanged)
    Q_PROPERTY(QStringList llsMappedTables READ llsMappedTables NOTIFY analysisChanged)
    Q_PROPERTY(QStringList slsMappedFragments READ slsMappedFragments NOTIFY analysisChanged)
    Q_PROPERTY(QString signalingPayloadJson READ signalingPayloadJson NOTIFY analysisChanged)
    Q_PROPERTY(QString captureStatus READ captureStatus CONSTANT)
    Q_PROPERTY(QString editorStatus READ editorStatus CONSTANT)
    Q_PROPERTY(QString parserStatus READ parserStatus CONSTANT)

public:
    explicit Atsc3PcapExtractor(QObject* parent = nullptr);
    ~Atsc3PcapExtractor() override;

    QString pcapPath() const;
    QString outputDir() const;
    QString defaultOutputRoot() const;
    QString status() const;
    bool busy() const;

    qulonglong packetCount() const;
    qulonglong llsPacketCount() const;
    qulonglong sltUpdateCount() const;
    qulonglong alcPacketCount() const;
    int llsTableCount() const;
    QStringList llsTables() const;
    int artifactCount() const;
    QStringList artifactTypeSummary() const;
    QStringList artifacts() const;
    QStringList pcapSummary() const;
    QStringList ipUdpFlows() const;
    QStringList signalingSummary() const;
    QStringList slsDocuments() const;
    QStringList routeDashSummary() const;
    QStringList nrtArtifacts() const;
    QStringList applicationInfos() const;
    QStringList validationIssues() const;
    QStringList llsMappedTables() const;
    QStringList slsMappedFragments() const;
    QString signalingPayloadJson() const;
    QString captureStatus() const;
    QString editorStatus() const;
    QString parserStatus() const;

    Q_INVOKABLE void processPcap(const QString& pcapPathOrUrl, const QString& outputRoot);
    void processPcapBlocking(const QString& pcapPathOrUrl, const QString& outputRoot);
    Q_INVOKABLE void clear();
    // Compacta a sinalização extraída (pasta da execução) num .zip no destino.
    Q_INVOKABLE bool exportSignalingZip(const QString& destPathOrUrl);

signals:
    void pcapPathChanged();
    void outputDirChanged();
    void statusChanged();
    void busyChanged();
    void statsChanged();
    void llsTablesChanged();
    void artifactsChanged();
    void analysisChanged();
    void stageChanged(int index, const QString& label);
    void packetProgress(qulonglong count);

private:
    void resetLibState();
    void configureLibLogging();
    void processPacket(block_t* rawPacket);
    void processLlsPacket(udp_packet_t* udpPacket);
    void recordLlsTable(atsc3_lls_table_t* table);
    void processAlcPacket(udp_packet_t* udpPacket);
    void recordUdpFlow(udp_packet_t* udpPacket, bool routeFlow);
    void addFlowsFromUpdatedMetadata(lls_sls_alc_monitor_t* monitor);
    void refreshArtifacts();
    void refreshDerivedAnalysis();
    QString classifyArtifact(const QString& relativePath, const QString& absolutePath) const;
    QString formatIp(uint32_t ip) const;
    QString formatUdpEndpoint(uint32_t ip, uint16_t port) const;
    QString describeXmlRoot(const QString& absolutePath) const;
    QStringList summarizeMpd(const QString& relativePath, const QString& absolutePath) const;
    QStringList summarizeBald(const QString& relativePath, const QString& absolutePath) const;
    QStringList summarizeStsid(const QString& relativePath, const QString& absolutePath) const;
    QString llsPayloadName(uint8_t tableId) const;
    QString llsPayloadDescription(uint8_t tableId) const;
    QString slsFragmentName(const QString& relativePath, const QString& absolutePath) const;
    QString slsFragmentDescription(const QString& fragmentName) const;
    QString serviceContextIdForPath(const QString& relativePath) const;
    void setStatus(const QString& status);
    void setBusy(bool busy);
    QString normalizeLocalPath(const QString& pathOrUrl) const;
    QString createRunDirectory(const QString& outputRoot, const QString& pcapPath) const;

    void runExtraction(const QString& localPcapPath);
    void onExtractionFinished();
    void emitStage(int index, const QString& label);

    static void onMetadataFragmentsUpdated(lls_sls_alc_monitor_t* monitor);

    QFutureWatcher<void> extractionWatcher_;
    bool runningAsync_ = false;
    QString extractionError_;

    QString pcapPath_;
    QString outputDir_;
    QString status_;
    bool busy_ = false;

    qulonglong packetCount_ = 0;
    qulonglong llsPacketCount_ = 0;
    qulonglong sltUpdateCount_ = 0;
    qulonglong alcPacketCount_ = 0;
    QStringList llsTables_;
    QSet<QString> llsTableKeys_;
    QStringList artifactTypeSummary_;
    QStringList artifacts_;
    QStringList pcapSummary_;
    QStringList ipUdpFlows_;
    QStringList signalingSummary_;
    QStringList slsDocuments_;
    QStringList routeDashSummary_;
    QStringList nrtArtifacts_;
    QStringList applicationInfos_;
    QStringList validationIssues_;
    QStringList llsMappedTables_;
    QStringList slsMappedFragments_;
    QString signalingPayloadJson_;
    QMap<QString, qulonglong> udpFlowPacketCounts_;
    QMap<QString, qulonglong> routeFlowPacketCounts_;

    lls_slt_monitor_t* llsSltMonitor_ = nullptr;
    lls_sls_alc_monitor_t* primaryAlcMonitor_ = nullptr;
    atsc3_alc_arguments_t* alcArguments_ = nullptr;
    atsc3_alc_session_t* alcSession_ = nullptr;
    QSet<int> monitoredRouteServices_;
};
