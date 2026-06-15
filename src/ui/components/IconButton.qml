import QtQuick
import QtQuick.Controls
import AtabaqueStudio

AbstractButton {
    id: control

    property string iconKind: "settings"
    property color iconColor: Theme.ink
    property int iconSize: 18
    property real iconRotation: 0
    property string tooltip: ""

    implicitWidth: 36
    implicitHeight: 36
    hoverEnabled: true

    ToolTip.visible: tooltip.length > 0 && hovered
    ToolTip.delay: 450
    ToolTip.text: tooltip

    background: Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: control.down ? Theme.line
             : control.hovered && control.enabled ? Theme.hoverSoft : "transparent"
        Behavior on color { ColorAnimation { duration: 110 } }
    }

    contentItem: Item {
        Image {
            anchors.centerIn: parent
            width: control.iconSize
            height: control.iconSize
            source: Theme.icon(control.iconKind, control.iconSize,
                               control.enabled ? control.iconColor : Theme.textMuted)
            fillMode: Image.PreserveAspectFit
            smooth: true
            rotation: control.iconRotation
            opacity: control.enabled ? 1.0 : 0.35
        }
    }
}
