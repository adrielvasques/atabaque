import QtQuick
import QtQuick.Controls
import AtabaqueStudio

TreeView {
    id: tree
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    property int selectedId: -1
    signal nodeSelected(int id)

    function expandAll() { expandRecursively(-1, -1) }
    function collapseAll() { collapseRecursively(-1) }

    // Reexpande automaticamente a cada documento carregado.
    Connections {
        target: tree.model
        function onModelReset() { Qt.callLater(tree.expandAll) }
    }
    Component.onCompleted: Qt.callLater(tree.expandAll)

    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
    ScrollBar.horizontal: ScrollBar { policy: ScrollBar.AsNeeded }

    delegate: Item {
        id: del

        readonly property real indentation: 16
        readonly property real basePad: 10

        required property TreeView treeView
        required property bool isTreeNode
        required property bool expanded
        required property bool hasChildren
        required property int depth
        required property int row

        // roles do XmlTreeModel
        required property int nodeType
        required property string tagName
        required property string attributesText
        required property string value
        required property int nodeId

        readonly property bool selected: del.nodeId === tree.selectedId
        readonly property bool isElement: del.nodeType === 0
        readonly property bool isLeaf: del.isElement && !del.hasChildren
        readonly property string attrsTrim: del.attributesText.length > 60
            ? del.attributesText.substring(0, 60) + "…"
            : del.attributesText

        implicitWidth: contentRow.x + contentRow.implicitWidth + del.basePad
        implicitHeight: 26

        Rectangle {
            anchors.fill: parent
            color: del.selected ? Theme.selectionBg
                 : rowHover.hovered ? Theme.rowHover : "transparent"
        }
        HoverHandler { id: rowHover }
        TapHandler {
            onTapped: {
                tree.selectedId = del.nodeId
                tree.nodeSelected(del.nodeId)
                if (del.hasChildren)
                    del.treeView.toggleExpanded(del.row)
            }
        }

        // guias de indentação (uma linha vertical por nível ancestral)
        Repeater {
            model: del.depth
            delegate: Rectangle {
                required property int index
                x: del.basePad + index * del.indentation + 6
                width: 1
                height: del.height
                color: Theme.line
                opacity: 0.6
            }
        }

        // chevron (indicador; o clique na linha inteira alterna a expansão)
        Image {
            x: del.basePad + del.depth * del.indentation + 1
            anchors.verticalCenter: parent.verticalCenter
            width: 12
            height: 12
            visible: del.hasChildren
            source: Theme.icon("chevron", 12, Theme.textMuted)
            rotation: del.expanded ? 90 : 0
            Behavior on rotation { NumberAnimation { duration: 110 } }
        }

        Row {
            id: contentRow
            x: del.basePad + del.depth * del.indentation + 18
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            // --- Elemento: abertura ---
            Text {
                visible: del.isElement
                text: "<"
                color: Theme.syntaxPunct
                font.family: Theme.monoFamily
                font.pixelSize: 13
            }
            Text {
                visible: del.isElement
                text: del.tagName
                color: Theme.syntaxTag
                font.family: Theme.monoFamily
                font.pixelSize: 13
                font.weight: Font.DemiBold
            }
            Text {
                visible: del.isElement && del.attrsTrim.length > 0
                text: " " + del.attrsTrim
                color: Theme.syntaxAttr
                font.family: Theme.monoFamily
                font.pixelSize: 13
            }
            // container ou folha-vazia: fechamento da própria tag
            Text {
                visible: del.isElement && !(del.isLeaf && del.value.length > 0)
                text: del.hasChildren ? ">" : "/>"
                color: Theme.syntaxPunct
                font.family: Theme.monoFamily
                font.pixelSize: 13
            }
            // folha com valor: >valor</tag>
            Text {
                visible: del.isLeaf && del.value.length > 0
                text: ">"
                color: Theme.syntaxPunct
                font.family: Theme.monoFamily
                font.pixelSize: 13
            }
            Text {
                visible: del.isLeaf && del.value.length > 0
                text: del.value
                color: Theme.syntaxValue
                font.family: Theme.monoFamily
                font.pixelSize: 13
            }
            Text {
                visible: del.isLeaf && del.value.length > 0
                text: "</" + del.tagName + ">"
                color: Theme.syntaxPunct
                font.family: Theme.monoFamily
                font.pixelSize: 13
            }

            // --- Texto / CDATA avulso ---
            Text {
                visible: del.nodeType === 1 || del.nodeType === 3
                text: (del.nodeType === 3 ? "CDATA: " : "") + del.value
                color: Theme.syntaxValue
                font.family: Theme.monoFamily
                font.pixelSize: 13
            }

            // --- Comentário ---
            Text {
                visible: del.nodeType === 2
                text: "<!-- " + del.value + " -->"
                color: Theme.textMuted
                font.family: Theme.monoFamily
                font.pixelSize: 13
                font.italic: true
            }
        }
    }
}
