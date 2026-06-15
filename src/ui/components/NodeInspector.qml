import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import AtabaqueStudio

Rectangle {
    id: inspector

    property var xmlModel: null
    property int nodeId: -1

    property var info: ({})
    property var attrs: []

    // Métricas compartilhadas pelo property grid (identidade + atributos).
    property real nameColWidth: 120
    readonly property real minNameCol: 56
    readonly property real minValueCol: 110
    readonly property real rowHeight: 30

    color: Theme.cardBg

    function refresh() {
        info = (xmlModel && nodeId >= 0) ? xmlModel.nodeInfo(nodeId) : ({})
        attrs = (xmlModel && nodeId >= 0) ? xmlModel.attributes(nodeId) : []
        tagValueCell.text = info.name !== undefined ? info.name : ""
        textValueCell.text = info.value !== undefined ? info.value : ""
    }

    function clampNameCol(target) {
        return Math.max(minNameCol, Math.min(target, grid.width - minValueCol))
    }

    onNodeIdChanged: refresh()
    Connections {
        target: inspector.xmlModel
        function onModelReset() { inspector.refresh() }
        function onModifiedChanged() { inspector.refresh() }
    }

    // Estado vazio
    EmptyState {
        anchors.centerIn: parent
        width: parent.width * 0.8
        visible: inspector.nodeId < 0
        message: "Nenhum nó selecionado."
        hint: "Clique em um nó da árvore para editar."
    }

    ScrollView {
        anchors.fill: parent
        clip: true
        visible: inspector.nodeId >= 0
        contentWidth: availableWidth

        ColumnLayout {
            width: inspector.width
            spacing: 12

            Text {
                Layout.fillWidth: true
                Layout.margins: 16
                Layout.bottomMargin: 0
                text: "Inspetor de Nó"
                color: Theme.ink
                font.family: Theme.fontFamily
                font.pixelSize: 15
                font.weight: Font.DemiBold
            }

            // Property grid único: identidade (tag/texto) + atributos.
            Rectangle {
                id: grid
                Layout.fillWidth: true
                Layout.leftMargin: 16
                Layout.rightMargin: 16
                implicitHeight: gridCol.implicitHeight
                color: Theme.cardBg
                border.color: Theme.line
                border.width: 1
                radius: Theme.radiusSm
                clip: true

                onWidthChanged: inspector.nameColWidth = inspector.clampNameCol(inspector.nameColWidth)

                Column {
                    id: gridCol
                    width: parent.width

                    // Cabeçalho das colunas
                    Rectangle {
                        width: parent.width
                        height: 26
                        color: Theme.cardHover
                        Text {
                            text: "Propriedade"
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            anchors.verticalCenter: parent.verticalCenter
                            x: 10
                            width: inspector.nameColWidth - 14
                            elide: Text.ElideRight
                        }
                        Text {
                            text: "Valor"
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            anchors.verticalCenter: parent.verticalCenter
                            x: inspector.nameColWidth + 10
                        }
                        Rectangle {
                            width: parent.width; height: 1
                            color: Theme.line
                            anchors.bottom: parent.bottom
                        }
                    }

                    // Identidade: tag (só elementos)
                    Rectangle {
                        width: gridCol.width
                        height: inspector.rowHeight
                        visible: inspector.info.type === 0
                        color: tagHover.hovered ? Theme.rowHover : "transparent"
                        HoverHandler { id: tagHover }

                        Text {
                            x: 10
                            width: inspector.nameColWidth - 14
                            anchors.verticalCenter: parent.verticalCenter
                            text: "tag"
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            elide: Text.ElideRight
                        }
                        NodeInspectorCell {
                            id: tagValueCell
                            x: inspector.nameColWidth
                            width: parent.width - inspector.nameColWidth
                            height: parent.height
                            textColor: Theme.syntaxTag
                            placeholder: "nome do elemento"
                            onCommitted: function(value) {
                                if (inspector.nodeId >= 0 && value.length > 0)
                                    inspector.xmlModel.setTagName(inspector.nodeId, value)
                            }
                        }
                        Rectangle {
                            width: parent.width; height: 1
                            color: Theme.line
                            anchors.bottom: parent.bottom
                        }
                    }

                    // Identidade: texto/valor (folhas, nós de texto; containers não têm)
                    Rectangle {
                        width: gridCol.width
                        height: inspector.rowHeight
                        visible: inspector.info.type !== 0 || inspector.info.hasChildren !== true
                        color: textHover.hovered ? Theme.rowHover : "transparent"
                        HoverHandler { id: textHover }

                        Text {
                            x: 10
                            width: inspector.nameColWidth - 14
                            anchors.verticalCenter: parent.verticalCenter
                            text: inspector.info.type === 0 ? "texto" : "valor"
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            elide: Text.ElideRight
                        }
                        NodeInspectorCell {
                            id: textValueCell
                            x: inspector.nameColWidth
                            width: parent.width - inspector.nameColWidth
                            height: parent.height
                            textColor: Theme.ink
                            placeholder: "vazio — clique para adicionar"
                            onCommitted: function(value) {
                                if (inspector.nodeId >= 0)
                                    inspector.xmlModel.setValue(inspector.nodeId, value)
                            }
                        }
                        Rectangle {
                            width: parent.width; height: 1
                            color: Theme.line
                            anchors.bottom: parent.bottom
                        }
                    }

                    // Seção: cabeçalho de atributos com ação de adicionar (só elementos)
                    Rectangle {
                        width: gridCol.width
                        height: 24
                        visible: inspector.info.type === 0
                        color: Theme.cardHover

                        Text {
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: "ATRIBUTOS"
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            font.letterSpacing: 0.5
                        }
                        IconButton {
                            anchors.right: parent.right
                            anchors.rightMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                            iconKind: "plus"
                            iconColor: Theme.accent
                            iconSize: 14
                            implicitWidth: 22
                            implicitHeight: 22
                            onClicked: {
                                inspector.xmlModel.setAttribute(inspector.nodeId, "novoAtributo", "")
                                inspector.refresh()
                            }
                        }
                        Rectangle {
                            width: parent.width; height: 1
                            color: Theme.line
                            anchors.top: parent.top
                        }
                        Rectangle {
                            width: parent.width; height: 1
                            color: Theme.line
                            anchors.bottom: parent.bottom
                        }
                    }

                    // Linhas de atributos
                    Repeater {
                        model: inspector.attrs
                        delegate: Rectangle {
                            id: row
                            required property var modelData
                            required property int index
                            width: gridCol.width
                            height: inspector.rowHeight
                            color: rowHover.hovered ? Theme.rowHover
                                   : (index % 2 === 1 ? Theme.cardHover : "transparent")

                            HoverHandler { id: rowHover }

                            NodeInspectorCell {
                                x: 0
                                width: inspector.nameColWidth
                                height: parent.height
                                text: row.modelData.name
                                textColor: Theme.syntaxAttr
                                placeholder: "atributo"
                                onCommitted: function(value) {
                                    if (value !== row.modelData.name && value.length > 0)
                                        inspector.xmlModel.renameAttribute(
                                            inspector.nodeId, row.modelData.name, value)
                                }
                            }
                            NodeInspectorCell {
                                x: inspector.nameColWidth
                                width: parent.width - inspector.nameColWidth
                                height: parent.height
                                text: row.modelData.value
                                textColor: Theme.ink
                                placeholder: "valor"
                                trailingAction: true
                                trailingActionVisible: rowHover.hovered
                                onCommitted: function(value) {
                                    inspector.xmlModel.setAttribute(
                                        inspector.nodeId, row.modelData.name, value)
                                }
                                onTrailingActionTriggered: {
                                    inspector.xmlModel.removeAttribute(
                                        inspector.nodeId, row.modelData.name)
                                    inspector.refresh()
                                }
                            }
                            Rectangle {
                                width: parent.width; height: 1
                                color: Theme.line
                                anchors.bottom: parent.bottom
                            }
                        }
                    }

                    // Empty state dos atributos
                    Item {
                        width: parent.width
                        height: 32
                        visible: inspector.info.type === 0 && inspector.attrs.length === 0
                        Text {
                            anchors.centerIn: parent
                            text: "Sem atributos — use + para adicionar"
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.italic: true
                        }
                    }
                }

                // Divisor vertical arrastável (corre por todo o grid)
                Rectangle {
                    id: divider
                    x: inspector.nameColWidth
                    width: 1
                    height: parent.height
                    color: dividerArea.containsMouse || dividerArea.pressed
                           ? Theme.accent : Theme.line

                    MouseArea {
                        id: dividerArea
                        anchors.fill: parent
                        anchors.leftMargin: -5
                        anchors.rightMargin: -5
                        hoverEnabled: true
                        cursorShape: Qt.SplitHCursor
                        onPositionChanged: function(mouse) {
                            if (!pressed)
                                return
                            var p = mapToItem(grid, mouse.x, mouse.y)
                            inspector.nameColWidth = inspector.clampNameCol(p.x)
                        }
                    }
                }
            }

            Item { Layout.preferredHeight: 8 }
        }
    }
}
