import QtQuick
import AtabaqueStudio

Rectangle {
    id: pill
    property string text: "COMPLETED"
    // tone: "accent" | "success" | "danger"
    property string tone: "accent"

    readonly property color toneColor: tone === "success" ? Theme.success
                                      : tone === "danger" ? Theme.danger
                                      : Theme.accentDark

    implicitWidth: label.implicitWidth + 24
    implicitHeight: 26
    radius: Theme.radiusPill
    color: Theme.accentSoft
    border.color: Theme.accentSoftBorder
    border.width: 1

    Text {
        id: label
        anchors.centerIn: parent
        text: pill.text
        color: pill.toneColor
        font.family: Theme.fontFamily
        font.pixelSize: 12
        font.weight: Font.Bold
    }
}
