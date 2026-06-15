import QtQuick
import QtQuick.Layouts
import AtabaqueStudio

ColumnLayout {
    property string message: "Nenhum dado ainda."
    property string hint: ""

    spacing: 6

    Text {
        Layout.fillWidth: true
        text: parent.message
        color: Theme.textMuted
        font.family: Theme.fontFamily
        font.pixelSize: 14
        font.weight: Font.DemiBold
        wrapMode: Text.WordWrap
        horizontalAlignment: Text.AlignHCenter
    }

    Text {
        Layout.fillWidth: true
        visible: parent.hint.length > 0
        text: parent.hint
        color: Theme.textMuted
        opacity: 0.85
        font.family: Theme.fontFamily
        font.pixelSize: 13
        wrapMode: Text.WordWrap
        horizontalAlignment: Text.AlignHCenter
    }
}
