import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import AtabaqueStudio

Item {
    id: page

    readonly property string selectedName: atsc3Extractor.pcapPath.length > 0
        ? atsc3Extractor.pcapPath.split("/").pop()
        : ""

    property int currentStage: 0
    property var pktCount: 0

    Connections {
        target: atsc3Extractor
        function onStageChanged(index, label) { page.currentStage = index }
        function onPacketProgress(count) { page.pktCount = count }
        function onBusyChanged() {
            if (atsc3Extractor.busy) { page.currentStage = 0; page.pktCount = 0 }
        }
    }

    FileDialog {
        id: pcapDialog
        title: "Importar arquivo PCAP"
        nameFilters: ["Capturas PCAP (*.pcap *.pcapng)", "Todos os arquivos (*)"]
        onAccepted: atsc3Extractor.processPcap(selectedFile, atsc3Extractor.defaultOutputRoot)
    }

    FileDialog {
        id: zipDialog
        title: "Salvar sinalização (.zip)"
        fileMode: FileDialog.SaveFile
        nameFilters: ["Arquivo ZIP (*.zip)", "Todos os arquivos (*)"]
        currentFile: page.selectedName.length > 0
            ? "file://" + atsc3Extractor.defaultOutputRoot + "/"
              + page.selectedName.replace(/\.[^.]+$/, "") + "-sinalizacao.zip"
            : ""
        onAccepted: atsc3Extractor.exportSignalingZip(selectedFile)
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // ----- Utility bar -----
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 44
            color: Theme.bg

            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Theme.line
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 12

                Text {
                    text: "Analisador de XML"
                    color: Theme.ink
                    font.family: Theme.fontFamily
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                }

                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 18
                    color: Theme.line
                }

                Text {
                    Layout.fillWidth: true
                    text: page.selectedName.length > 0 ? page.selectedName : "Nenhum PCAP"
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    elide: Text.ElideMiddle
                }

                IconButton {
                    iconKind: "import"
                    iconColor: Theme.textMuted
                    iconSize: 16
                    implicitWidth: 30
                    implicitHeight: 30
                    tooltip: "Importar PCAP…"
                    enabled: !atsc3Extractor.busy
                    onClicked: pcapDialog.open()
                }

                IconButton {
                    iconKind: "save"
                    iconColor: Theme.textMuted
                    iconSize: 16
                    implicitWidth: 30
                    implicitHeight: 30
                    tooltip: "Salvar sinalização (.zip)"
                    visible: analyzer.allItems.length > 0
                    enabled: !atsc3Extractor.busy && atsc3Extractor.outputDir.length > 0
                    onClicked: zipDialog.open()
                }

                IconButton {
                    iconKind: "trash"
                    iconColor: Theme.textMuted
                    iconSize: 15
                    implicitWidth: 30
                    implicitHeight: 30
                    tooltip: "Remover sessão"
                    visible: page.selectedName.length > 0
                    enabled: !atsc3Extractor.busy
                    onClicked: atsc3Extractor.clear()
                }
            }
        }

        // ----- Centro: drop zone (vazio) ou workspace -----
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // 1) Processando
            LoadingOverlay {
                anchors.fill: parent
                visible: atsc3Extractor.busy
                currentStage: page.currentStage
                packetCount: page.pktCount
                fileName: page.selectedName
            }

            // 2) Vazio -> drop zone
            PcapDropZone {
                anchors.centerIn: parent
                width: Math.min(parent.width - 96, 720)
                height: Math.min(parent.height - 96, 360)
                visible: !atsc3Extractor.busy && analyzer.allItems.length === 0
                onBrowseRequested: pcapDialog.open()
                onFileDropped: (fileUrl) =>
                    atsc3Extractor.processPcap(fileUrl, atsc3Extractor.defaultOutputRoot)
            }

            // 3) Carregado -> workspace
            XmlAnalyzer {
                id: analyzer
                anchors.fill: parent
                visible: !atsc3Extractor.busy && allItems.length > 0
                radius: 0
                border.width: 0
            }
        }
    }
}
