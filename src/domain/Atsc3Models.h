#pragma once

#include <QString>
#include <QStringList>
#include <cstdint>
#include <QList>

namespace atabaque {

struct PcapSummary {
    QString pcapPath;
    QString outputDir;
    uint64_t packets = 0;
    uint64_t llsPackets = 0;
    uint64_t sltUpdates = 0;
    uint64_t alcPackets = 0;
    uint32_t llsTableCount = 0;
    uint32_t artifactCount = 0;
};

struct IpUdpFlow {
    QString source;
    QString destination;
    uint64_t packets = 0;
    bool carriesLls = false;
    bool carriesRoute = false;
};

struct LlsTable {
    uint8_t tableId = 0;
    uint8_t groupId = 0;
    uint8_t groupCountMinus1 = 0;
    uint8_t version = 0;
    QString typeName;
    QString xmlPath;
};

struct Service {
    uint16_t serviceId = 0;
    QString shortServiceName;
    QString globalServiceId;
    QString slsProtocol;
    QString slsDestination;
};

struct SlsDocument {
    QString serviceId;
    QString documentType;
    QString path;
    QString rootElement;
};

struct RouteSession {
    QString serviceId;
    QString sourceIp;
    QString destinationIp;
    uint16_t destinationPort = 0;
    uint32_t tsi = 0;
    uint64_t packets = 0;
};

struct DashSummary {
    QString mpdPath;
    QString mpdType;
    QString profiles;
    uint32_t periodCount = 0;
    uint32_t adaptationSetCount = 0;
    uint32_t representationCount = 0;
    uint32_t initSegmentCount = 0;
    uint32_t mediaSegmentCount = 0;
    QStringList issues;
};

struct NrtArtifact {
    QString contentLocation;
    QString mimeType;
    QString path;
    QString status;
    uint32_t tsi = 0;
    uint32_t toi = 0;
    uint64_t sizeBytes = 0;
};

struct BaldApp {
    QString appContextId;
    QString appType;
    QString appId;
    QString appName;
    QString controlCode;
    QString bbandEntryPointUrl;
    QString bcastEntryPackageUrl;
    QString bcastEntryPointUrl;
    QList<uint32_t> lctTsiRefs;
};

struct ApplicationInfo {
    QString name;
    QString appId;
    QString appType;
    QString controlCode;
    QString status;
    QString baldPath;
    QStringList resources;
};

struct RouteObject {
    uint32_t tsi = 0;
    uint32_t toi = 0;
    QString contentLocation;
    QString contentType;
    QString filePath;
};

struct ValidationIssue {
    QString severity;
    QString area;
    QString message;
};

struct ExtractionSummary {
    QString pcapPath;
    QString outputDir;
    uint64_t packets = 0;
    uint64_t llsPackets = 0;
    uint64_t sltUpdates = 0;
    uint64_t alcPackets = 0;
    QStringList artifacts;
};

struct AnalysisSession {
    PcapSummary pcap;
    QList<IpUdpFlow> flows;
    QList<LlsTable> llsTables;
    QList<Service> services;
    QList<SlsDocument> slsDocuments;
    QList<RouteSession> routeSessions;
    QList<RouteObject> routeObjects;
    DashSummary dash;
    QList<NrtArtifact> nrtArtifacts;
    QList<ApplicationInfo> applications;
    QList<ValidationIssue> validationIssues;
};

} // namespace atabaque
