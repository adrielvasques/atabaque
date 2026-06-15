import QtQuick
import QtQuick.Controls
import AtabaqueStudio

Rectangle {
    id: codeEditor

    property alias text: area.text
    property bool readOnly: false
    property bool wrap: false

    color: Theme.codeBg

    // Seleciona tudo e copia para a área de transferência.
    function copyAll() {
        area.selectAll()
        area.copy()
        area.deselect()
    }

    readonly property real lineH: area.lineCount > 0
        ? Math.max(1, (flick.contentHeight - area.topPadding - area.bottomPadding) / area.lineCount)
        : area.font.pixelSize * 1.4

    Row {
        anchors.fill: parent

        // Gutter de numeração (oculto ao quebrar linha, p/ alinhamento limpo)
        Rectangle {
            id: gutter
            width: codeEditor.wrap ? 0 : 54
            visible: !codeEditor.wrap
            height: parent.height
            color: Theme.gutterBg
            clip: true

            Rectangle {
                anchors.right: parent.right
                width: 1
                height: parent.height
                color: Theme.line
            }

            Column {
                x: 0
                y: area.topPadding - flick.contentY
                width: gutter.width - 12

                Repeater {
                    model: Math.max(area.lineCount, 1)
                    delegate: Text {
                        required property int index
                        width: gutter.width - 12
                        height: codeEditor.lineH
                        horizontalAlignment: Text.AlignRight
                        verticalAlignment: Text.AlignTop
                        text: index + 1
                        color: Theme.gutterText
                        font.family: Theme.monoFamily
                        font.pixelSize: 13
                    }
                }
            }
        }

        // Área de código
        Flickable {
            id: flick
            width: parent.width - gutter.width - (minimap.visible ? minimap.width : 0)
            height: parent.height
            clip: true
            contentWidth: codeEditor.wrap ? width : area.contentWidth

            ScrollBar.vertical: ScrollBar {
                id: vbar
                // o minimapa já indica a posição: evita as duas barras se cruzando
                policy: minimap.visible ? ScrollBar.AlwaysOff : ScrollBar.AsNeeded
                width: 11
                contentItem: Rectangle {
                    implicitWidth: 8
                    radius: 4
                    color: vbar.pressed ? Theme.accent
                           : (vbar.hovered ? Theme.textMuted : Theme.line)
                }
            }
            ScrollBar.horizontal: ScrollBar {
                id: hbar
                // inteligente: aparece só quando há conteúdo cortado à direita
                policy: ScrollBar.AsNeeded
                height: 12
                contentItem: Rectangle {
                    implicitHeight: 9
                    radius: 4
                    color: hbar.pressed ? Theme.accent
                           : (hbar.hovered ? Theme.textMuted : Theme.line)
                }
                background: Rectangle { color: Theme.gutterBg }
            }

            TextArea.flickable: TextArea {
                id: area
                readOnly: codeEditor.readOnly
                selectByMouse: true
                wrapMode: codeEditor.wrap ? TextArea.WrapAtWordBoundaryOrAnywhere : TextArea.NoWrap
                textFormat: TextEdit.PlainText
                color: Theme.ink
                font.family: Theme.monoFamily
                font.pixelSize: 13
                leftPadding: 12
                topPadding: 8
                bottomPadding: 18
                background: Rectangle { color: "transparent" }

                XmlHighlighter {
                    textDocument: area.textDocument
                    tagColor: Theme.syntaxTag
                    attrColor: Theme.syntaxAttr
                    valueColor: Theme.syntaxValue
                    commentColor: Theme.textMuted
                    punctColor: Theme.syntaxPunct
                }
            }
        }

        // Minimapa: visão geral de todo o código + navegação
        Rectangle {
            id: minimap
            width: 66
            height: parent.height
            // mostra só quando o TEXTO realmente transborda na vertical (sem wrap).
            // Usa area.contentHeight (altura só do texto) — flick.contentHeight é
            // inflado até a viewport e faria o minimapa aparecer sempre.
            visible: !codeEditor.wrap && area.contentHeight > flick.height + 8
            color: Theme.gutterBg
            clip: true

            Rectangle {
                anchors.left: parent.left
                width: 1; height: parent.height
                color: Theme.line
            }

            // todo o código reduzido para caber na altura do painel
            Text {
                id: miniText
                x: 5
                width: minimap.width - 8
                text: area.text
                textFormat: TextEdit.PlainText
                font.family: Theme.monoFamily
                font.pixelSize: Math.max(1.0, Math.min(3.0,
                    (minimap.height - 12) / Math.max(area.lineCount, 1) / 1.3))
                color: Theme.gutterText
                wrapMode: Text.NoWrap
                clip: true
            }

            // indicador da porção visível
            Rectangle {
                id: viewport
                x: 0
                width: minimap.width
                color: Theme.accent
                opacity: 0.16
                border.color: Theme.accent
                border.width: 1
                readonly property real maxScroll: Math.max(1, flick.contentHeight - flick.height)
                readonly property real contentH: Math.max(1, miniText.paintedHeight)
                height: Math.max(14, flick.height / Math.max(1, flick.contentHeight) * contentH)
                y: (flick.contentY / maxScroll) * (contentH - height)
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onPressed: (mouse) => scrollTo(mouse.y)
                onPositionChanged: (mouse) => { if (pressed) scrollTo(mouse.y) }
                function scrollTo(my) {
                    var contentH = Math.max(1, miniText.paintedHeight)
                    var vh = viewport.height
                    var r = (my - vh / 2) / Math.max(1, contentH - vh)
                    r = Math.max(0, Math.min(1, r))
                    flick.contentY = r * Math.max(0, flick.contentHeight - flick.height)
                }
            }
        }
    }
}
