import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import AtabaqueStudio

Item {
    id: overlay

    property int currentStage: 0
    property var packetCount: 0
    property string fileName: ""

    readonly property var stages: [
        "Abrindo PCAP",
        "Lendo pacotes (LLS/ROUTE)",
        "Reconstruindo artefatos ROUTE/SLS",
        "Catalogando sinalização",
        "Concluído"
    ]

    function fmtCount(n) {
        if (n >= 1000000) return (n / 1000000).toFixed(1) + "M"
        if (n >= 1000) return (n / 1000).toFixed(1) + "k"
        return "" + n
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(parent.width - 96, 520)
        implicitHeight: card.implicitHeight + 48
        radius: Theme.radiusCard
        color: Theme.cardBg
        border.color: Theme.line
        border.width: 1

        ColumnLayout {
            id: card
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: 28
            anchors.rightMargin: 28
            spacing: 16

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                Text {
                    text: "Processando captura"
                    color: Theme.ink
                    font.family: Theme.fontFamily
                    font.pixelSize: 17
                    font.weight: Font.DemiBold
                }
                Text {
                    Layout.fillWidth: true
                    visible: overlay.fileName.length > 0
                    text: overlay.fileName
                    color: Theme.textMuted
                    font.family: Theme.monoFamily
                    font.pixelSize: 12
                    elide: Text.ElideMiddle
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 10

                Repeater {
                    model: overlay.stages
                    delegate: RowLayout {
                        id: stageRow
                        required property string modelData
                        required property int index
                        Layout.fillWidth: true
                        spacing: 10

                        readonly property bool done: stageRow.index < overlay.currentStage
                        readonly property bool active: stageRow.index === overlay.currentStage

                        // indicador de estado
                        Item {
                            Layout.preferredWidth: 22
                            Layout.preferredHeight: 22

                            Rectangle {
                                anchors.centerIn: parent
                                visible: !stageRow.active
                                width: 20; height: 20; radius: 10
                                color: stageRow.done ? Theme.accent : "transparent"
                                border.color: stageRow.done ? Theme.accent : Theme.line
                                border.width: stageRow.done ? 0 : 2
                                Image {
                                    anchors.centerIn: parent
                                    visible: stageRow.done
                                    width: 12; height: 12
                                    source: Theme.icon("check", 12, "#ffffff")
                                }
                            }
                            Spinner {
                                anchors.centerIn: parent
                                visible: stageRow.active
                                width: 22; height: 22
                                lineWidth: 2.5
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: stageRow.modelData
                            color: stageRow.active ? Theme.accent
                                   : (stageRow.done ? Theme.ink : Theme.textMuted)
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            font.weight: stageRow.active ? Font.DemiBold : Font.Normal
                        }
                    }
                }
            }
        }
    }
}
