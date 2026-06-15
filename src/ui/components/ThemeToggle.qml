import QtQuick
import AtabaqueStudio

Rectangle {
    id: toggle

    implicitWidth: 40
    implicitHeight: 40
    radius: width / 2
    color: Theme.cardBg
    border.color: Theme.line
    border.width: 1

    IconButton {
        anchors.centerIn: parent
        iconKind: Theme.dark ? "sun" : "moon"
        iconColor: Theme.accent
        iconSize: 18
        width: 38
        height: 38
        onClicked: UiPreferences.darkMode = !UiPreferences.darkMode
    }
}
