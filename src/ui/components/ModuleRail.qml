import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import AtabaqueStudio

Rectangle {
    id: rail

    property int currentIndex: 0
    signal moduleSelected(int index)

    readonly property var modules: [
        { kind: "xml",     label: "Analisador de XML" },
        { kind: "antenna", label: "Captura em Tempo Real" },
        { kind: "edit",    label: "Editor de PCAP" },
        { kind: "code",    label: "Parser de Aplicações" }
    ]

    implicitWidth: 52
    color: Theme.railBg

    Rectangle {
        anchors.right: parent.right
        width: 1
        height: parent.height
        color: Theme.line
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: 8
        anchors.bottomMargin: 8
        spacing: 4

        // ----- Módulos -----
        Repeater {
            model: rail.modules

            delegate: Rectangle {
                id: railItem
                required property var modelData
                required property int index

                readonly property bool active: rail.currentIndex === railItem.index

                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 44
                Layout.preferredHeight: 44
                radius: Theme.radiusMd
                color: active ? Theme.railActive
                     : itemHover.hovered ? Theme.hoverSoft : "transparent"

                Behavior on color { ColorAnimation { duration: 110 } }

                Rectangle {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: 3
                    height: 22
                    radius: 1.5
                    color: Theme.accent
                    visible: railItem.active
                }

                Image {
                    anchors.centerIn: parent
                    width: 20
                    height: 20
                    source: Theme.icon(railItem.modelData.kind, 20,
                                       railItem.active ? Theme.accent : Theme.textMuted)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }

                HoverHandler { id: itemHover }
                TapHandler {
                    onTapped: {
                        rail.currentIndex = railItem.index
                        rail.moduleSelected(railItem.index)
                    }
                }

                ToolTip.visible: itemHover.hovered
                ToolTip.delay: 450
                ToolTip.text: railItem.modelData.label
            }
        }

        Item { Layout.fillHeight: true }

        // ----- Toggle de tema -----
        ThemeToggle {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: 34
            implicitHeight: 34
        }
    }
}
