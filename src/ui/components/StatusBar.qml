import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import AtabaqueStudio

Rectangle {
    id: statusBar

    implicitHeight: 26
    color: Theme.statusBarBg

    readonly property bool failed: atsc3Extractor.status.indexOf("Falha") === 0

    Rectangle {
        anchors.top: parent.top
        width: parent.width
        height: 1
        color: Theme.line
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 14

        BusyIndicator {
            visible: atsc3Extractor.busy
            running: atsc3Extractor.busy
            implicitWidth: 14
            implicitHeight: 14
        }

        Text {
            text: atsc3Extractor.status.length > 0 ? atsc3Extractor.status : "Pronto"
            color: statusBar.failed ? Theme.danger : Theme.accentDark
            font.family: Theme.fontFamily
            font.pixelSize: 11
            font.weight: Font.DemiBold
            elide: Text.ElideRight
            Layout.maximumWidth: 320
        }

        Rectangle {
            visible: atsc3Extractor.packetCount > 0
            Layout.preferredWidth: 1
            Layout.preferredHeight: 12
            color: Theme.line
        }

        Text {
            visible: atsc3Extractor.packetCount > 0
            text: atsc3Extractor.packetCount + " pacotes · "
                  + atsc3Extractor.llsTableCount + " tabelas LLS · "
                  + atsc3Extractor.artifactCount + " artefatos"
            color: Theme.textMuted
            font.family: Theme.monoFamily
            font.pixelSize: 11
            elide: Text.ElideRight
        }

        Item { Layout.fillWidth: true }

        Text {
            visible: atsc3Extractor.outputDir.length > 0
            text: atsc3Extractor.outputDir
            color: Theme.textMuted
            font.family: Theme.monoFamily
            font.pixelSize: 11
            elide: Text.ElideMiddle
            Layout.maximumWidth: 380
        }

        Text {
            text: "ATABAQUE · v0.1.0"
            color: Theme.textMuted
            font.family: Theme.monoFamily
            font.pixelSize: 11
            font.letterSpacing: 0.8
        }
    }
}
