#include "core/Atsc3PcapExtractor.h"
#include "core/UiPreferences.h"
#include "core/XmlSyntaxHighlighter.h"
#include "core/XmlTreeModel.h"
#include "ui/ThemeIconProvider.h"

#include <QCommandLineOption>
#include <QCommandLineParser>
#include <QCoreApplication>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QTextStream>
#include <qqml.h>

#include <cstdio>

namespace {

bool isHeadlessMode(int argc, char* argv[]) {
    for (int i = 1; i < argc; i++) {
        const QString arg = QString::fromLocal8Bit(argv[i]);
        if (arg == QStringLiteral("--pcap") || arg == QStringLiteral("-p") ||
            arg == QStringLiteral("--help") || arg == QStringLiteral("-h")) {
            return true;
        }
    }

    return false;
}

void writeSection(QTextStream& out, const QString& title, const QStringList& lines, int limit = 24) {
    out << title << ":\n";
    if (lines.isEmpty()) {
        out << "  (vazio)\n";
        return;
    }

    for (int i = 0; i < lines.size() && i < limit; i++) {
        out << "  " << lines[i] << "\n";
    }

    if (lines.size() > limit) {
        out << "  ... " << (lines.size() - limit) << " linhas omitidas\n";
    }
}

int runHeadless(int argc, char* argv[]) {
    QCoreApplication app(argc, argv);
    QCoreApplication::setOrganizationName(QStringLiteral("Atabaque"));
    QCoreApplication::setApplicationName(QStringLiteral("Atabaque Studio"));

    QCommandLineParser parser;
    parser.setApplicationDescription(QStringLiteral("Atabaque Studio headless PCAP extractor"));
    parser.addHelpOption();

    const QCommandLineOption pcapOption(
        QStringList() << QStringLiteral("p") << QStringLiteral("pcap"),
        QStringLiteral("PCAP de entrada"),
        QStringLiteral("path"));
    const QCommandLineOption outputOption(
        QStringList() << QStringLiteral("o") << QStringLiteral("output"),
        QStringLiteral("Diretorio raiz de saida"),
        QStringLiteral("path"));

    parser.addOption(pcapOption);
    parser.addOption(outputOption);
    parser.process(app);

    QTextStream out(stdout);
    QTextStream err(stderr);

    const QString pcapPath = parser.value(pcapOption);
    if (pcapPath.isEmpty()) {
        err << "Uso: atabaque-studio --pcap /caminho/captura.pcap [--output /saida]\n";
        return 2;
    }

    Atsc3PcapExtractor extractor;
    extractor.processPcapBlocking(pcapPath, parser.value(outputOption));

    out << "Status: " << extractor.status() << "\n";
    out << "Saida: " << extractor.outputDir() << "\n";
    out << "Pacotes: " << extractor.packetCount() << "\n";
    out << "Pacotes LLS: " << extractor.llsPacketCount() << "\n";
    out << "Tabelas LLS: " << extractor.llsTableCount() << "\n";
    out << "SLT updates: " << extractor.sltUpdateCount() << "\n";
    out << "ALC/ROUTE: " << extractor.alcPacketCount() << "\n";
    out << "Artefatos: " << extractor.artifactCount() << "\n";
    writeSection(out, QStringLiteral("Tipos de artefato"), extractor.artifactTypeSummary());
    writeSection(out, QStringLiteral("Fluxos IP/UDP"), extractor.ipUdpFlows(), 12);
    writeSection(out, QStringLiteral("Sinalizacao"), extractor.signalingSummary());
    writeSection(out, QStringLiteral("LLS mapeado"), extractor.llsMappedTables(), 24);
    writeSection(out, QStringLiteral("SLS fragmentos mapeados"), extractor.slsMappedFragments(), 24);
    writeSection(out, QStringLiteral("ROUTE/DASH"), extractor.routeDashSummary(), 24);
    writeSection(out, QStringLiteral("NRT"), extractor.nrtArtifacts(), 24);
    writeSection(out, QStringLiteral("Aplicacoes"), extractor.applicationInfos(), 24);
    writeSection(out, QStringLiteral("Inconsistencias"), extractor.validationIssues(), 24);
    if (!extractor.outputDir().isEmpty()) {
        out << "JSON de payloads XML:\n";
        out << "  " << extractor.outputDir() << "/signaling-payloads.json\n";
    }

    return extractor.status().startsWith(QStringLiteral("Falha")) ? 1 : 0;
}

int runGui(int argc, char* argv[]) {
    QGuiApplication app(argc, argv);
    QGuiApplication::setOrganizationName(QStringLiteral("Atabaque"));
    QGuiApplication::setApplicationName(QStringLiteral("Atabaque Studio"));
    // Associa a janela ao .desktop instalado (icone da taskbar no Wayland) e
    // define o icone embarcado da janela (X11 e fallback geral).
    QGuiApplication::setDesktopFileName(QStringLiteral("atabaque-studio"));
    QGuiApplication::setWindowIcon(QIcon(QStringLiteral(":/assets/atabaque-icon.png")));

    Atsc3PcapExtractor extractor;
    static UiPreferences uiPreferences;

    qmlRegisterSingletonInstance("AtabaqueStudio", 1, 0, "UiPreferences", &uiPreferences);
    qmlRegisterType<XmlTreeModel>("AtabaqueStudio", 1, 0, "XmlTreeModel");
    qmlRegisterType<XmlSyntaxHighlighter>("AtabaqueStudio", 1, 0, "XmlHighlighter");

    QQmlApplicationEngine engine;
    engine.addImageProvider(QStringLiteral("themeicons"), new ThemeIconProvider());
    engine.rootContext()->setContextProperty(QStringLiteral("atsc3Extractor"), &extractor);

    const QUrl url(QStringLiteral("qrc:/AtabaqueStudio/Main.qml"));
    QObject::connect(
        &engine,
        &QQmlApplicationEngine::objectCreationFailed,
        &app,
        []() { QCoreApplication::exit(-1); },
        Qt::QueuedConnection);
    engine.load(url);

    return app.exec();
}

} // namespace

int main(int argc, char* argv[]) {
    if (isHeadlessMode(argc, argv)) {
        return runHeadless(argc, argv);
    }

    return runGui(argc, argv);
}
