import QtQuick
import QtQuick.Controls
import AtabaqueStudio

Button {
    id: control
    // variant: "primary" | "secondary" | "ghost"
    property string variant: "secondary"
    property string iconKind: ""

    readonly property bool isPrimary: variant === "primary"
    readonly property bool isGhost: variant === "ghost"

    font.family: Theme.fontFamily
    font.pixelSize: 14
    font.weight: Font.DemiBold
    hoverEnabled: true

    leftPadding: 16
    rightPadding: 16
    topPadding: 9
    bottomPadding: 9

    readonly property color fgColor: !control.enabled ? Theme.textMuted
                                   : isPrimary ? "#ffffff"
                                   : isGhost ? Theme.accent
                                   : Theme.ink

    contentItem: Row {
        spacing: control.text.length > 0 && control.iconKind.length > 0 ? 8 : 0
        Image {
            anchors.verticalCenter: parent.verticalCenter
            visible: control.iconKind.length > 0
            width: visible ? 16 : 0
            height: 16
            source: control.iconKind.length > 0
                    ? Theme.icon(control.iconKind, 16, control.fgColor) : ""
            fillMode: Image.PreserveAspectFit
            smooth: true
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: control.text.length > 0
            text: control.text
            color: control.fgColor
            font: control.font
        }
    }

    background: Rectangle {
        radius: Theme.radiusMd
        color: {
            if (control.isGhost)
                return control.hovered && control.enabled ? Theme.accentSoft : "transparent"
            if (control.isPrimary)
                return !control.enabled ? "#e3c4b1"
                     : control.down ? Theme.accentDark
                     : control.hovered ? "#d06f36" : Theme.accent
            return !control.enabled ? "#f1e8dd"
                 : control.hovered ? Theme.cardHover : Theme.cardBg
        }
        border.width: control.isPrimary ? 0 : 1
        border.color: control.isGhost
                      ? "transparent"
                      : (control.hovered && control.enabled ? Theme.cardBorderHover : Theme.line)

        Behavior on color { ColorAnimation { duration: 110 } }
    }
}
