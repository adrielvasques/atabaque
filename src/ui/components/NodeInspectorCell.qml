import QtQuick
import QtQuick.Controls
import AtabaqueStudio

// Célula editável inline do grid de propriedades. Aparenta texto plano e vira
// um campo de edição ao receber foco (duplo-clique ou Enter), no estilo do
// property inspector do MATLAB. Pode hospedar uma ação à direita (ex.: excluir)
// que vive dentro da própria caixa, ficando envolvida pela borda de foco.
TextField {
    id: cell

    property color textColor: Theme.ink
    // Texto mutado mostrado quando a célula está vazia (empty state).
    property string placeholder: ""
    // Habilita o botão de ação embutido à direita e reserva espaço para ele.
    property bool trailingAction: false
    // Controla a visibilidade do botão de ação (sem alterar o layout do texto).
    property bool trailingActionVisible: false
    // Emitido quando a edição termina.
    signal committed(string value)
    // Emitido ao acionar a ação à direita.
    signal trailingActionTriggered()

    color: textColor
    placeholderText: placeholder
    placeholderTextColor: Theme.textMuted
    font.family: Theme.monoFamily
    font.pixelSize: 13
    selectByMouse: true
    verticalAlignment: TextInput.AlignVCenter
    leftPadding: 10
    rightPadding: trailingAction ? 30 : 8
    topPadding: 0
    bottomPadding: 0
    clip: true

    background: Rectangle {
        color: cell.activeFocus ? Theme.fieldBg : "transparent"
        border.width: 0
        radius: 0
    }

    onEditingFinished: committed(text)

    IconButton {
        anchors.right: parent.right
        anchors.rightMargin: 3
        anchors.verticalCenter: parent.verticalCenter
        visible: cell.trailingAction
        opacity: cell.trailingActionVisible || cell.activeFocus ? 1 : 0
        enabled: opacity > 0
        iconKind: "trash"
        iconColor: Theme.danger
        iconSize: 14
        implicitWidth: 24
        implicitHeight: 24
        Behavior on opacity { NumberAnimation { duration: 90 } }
        onClicked: cell.trailingActionTriggered()
    }
}
