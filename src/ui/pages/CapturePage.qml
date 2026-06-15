import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import AtabaqueStudio

Item {
    id: page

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
                    text: "Captura em Tempo Real"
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
                    text: "Escuta IP/UDP via libpcap — módulo planejado"
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }
            }
        }

        // ----- Conteúdo -----
        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: availableWidth

            ColumnLayout {
                width: Math.min(Theme.contentMaxWidth, page.width - 56)
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 16

                DataListCard {
                    Layout.topMargin: 16
                    title: "Captura IP/UDP"
                    subtitle: "Módulo planejado para libpcap com descoberta LLS/SLS/ROUTE."
                    preferredHeight: 300
                    modelSource: [
                        atsc3Extractor.captureStatus,
                        "Filtro inicial: udp and dst host 224.0.23.60 and dst port 4937.",
                        "A captura usará a mesma pipeline da análise offline."
                    ]
                    emptyMessage: "Captura ainda não iniciada."
                }
            }
        }
    }
}
