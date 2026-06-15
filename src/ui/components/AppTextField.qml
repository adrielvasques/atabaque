import QtQuick
import QtQuick.Controls
import AtabaqueStudio

TextField {
    id: control

    color: Theme.ink
    placeholderTextColor: Theme.textMuted
    font.family: Theme.fontFamily
    font.pixelSize: 14
    selectByMouse: true
    leftPadding: 12
    rightPadding: 12
    topPadding: 10
    bottomPadding: 10

    background: Rectangle {
        radius: Theme.radiusMd
        color: control.enabled ? Theme.fieldBg : "#f3ece3"
        border.width: 1
        border.color: control.activeFocus ? Theme.accent : Theme.fieldBorder
        Behavior on border.color { ColorAnimation { duration: 110 } }
    }
}
