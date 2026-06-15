import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import AtabaqueStudio

Rectangle {
    id: panel
    property string title: ""
    property string subtitle: ""
    property var modelSource: []
    property int preferredHeight: 300
    property string emptyMessage: "Sem dados nesta seção."
    property string emptyHint: "Rode uma análise para preencher."
    property bool mono: false

    readonly property int rowCount: modelSource ? modelSource.length : 0

    radius: Theme.radiusCard
    color: Theme.cardBg
    border.color: Theme.line
    border.width: 1
    Layout.fillWidth: true
    Layout.preferredHeight: preferredHeight

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3

                Text {
                    Layout.fillWidth: true
                    text: panel.title
                    color: Theme.ink
                    font.family: Theme.fontFamily
                    font.pixelSize: 19
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    visible: panel.subtitle.length > 0
                    text: panel.subtitle
                    color: Theme.textMuted
                    wrapMode: Text.WordWrap
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                }
            }

            StatusPill {
                visible: panel.rowCount > 0
                text: panel.rowCount.toString()
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Theme.line
        }

        // Lista estilizada
        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            visible: panel.rowCount > 0
            model: panel.modelSource
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            delegate: Rectangle {
                width: ListView.view.width
                implicitHeight: rowText.implicitHeight + 18
                color: rowHover.hovered ? Theme.rowHover : "transparent"
                radius: Theme.radiusSm

                HoverHandler { id: rowHover }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 10

                    Rectangle {
                        Layout.alignment: Qt.AlignTop
                        Layout.topMargin: 11
                        width: 6
                        height: 6
                        radius: 3
                        color: Theme.accent
                        opacity: 0.7
                    }

                    Text {
                        id: rowText
                        Layout.fillWidth: true
                        Layout.topMargin: 9
                        Layout.bottomMargin: 9
                        text: modelData
                        color: Theme.ink
                        font.family: panel.mono ? Theme.monoFamily : Theme.fontFamily
                        font.pixelSize: 13
                        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                    }
                }
            }
        }

        EmptyState {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.alignment: Qt.AlignCenter
            visible: panel.rowCount === 0
            message: panel.emptyMessage
            hint: panel.emptyHint
        }
    }
}
