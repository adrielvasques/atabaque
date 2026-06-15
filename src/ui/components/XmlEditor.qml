import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import AtabaqueStudio

Rectangle {
    id: editor

    // conteúdo/origem do documento atual
    property string filePath: ""
    property bool hasDocument: false

    property bool codeMode: true
    property bool wrapCode: false
    readonly property int selectedId: treeView.selectedId

    radius: Theme.radiusCard
    color: Theme.cardBg
    border.color: Theme.line
    border.width: 1
    clip: true

    XmlTreeModel { id: xmlModel }


    function toLocalPath(u) {
        var s = "" + u
        return s.indexOf("file://") === 0 ? decodeURIComponent(s.substring(7)) : s
    }

    // chamado pelo XmlAnalyzer ao selecionar um item extraído.
    // Abre direto em modo Código para leitura completa da sinalização.
    function loadDocument(xml, path) {
        xmlModel.setXml(xml)
        editor.filePath = path || ""
        editor.hasDocument = true
        editor.codeMode = true
        treeView.selectedId = -1
        codeArea.text = xmlModel.toXmlString()
    }

    function syncFromCode() {
        if (editor.codeMode)
            xmlModel.setXml(codeArea.text)
    }
    function showCode() {
        codeArea.text = xmlModel.toXmlString()
        editor.codeMode = true
    }
    function showTree() {
        syncFromCode()
        editor.codeMode = false
    }

    function doSave() {
        if (!editor.hasDocument) return
        syncFromCode()
        if (editor.filePath.length > 0)
            xmlModel.saveToFile(editor.filePath)
        else
            saveDialog.open()
    }

    FileDialog {
        id: openDialog
        title: "Abrir XML"
        nameFilters: ["XML (*.xml *.mpd *.sls *.rusd *.bald)", "Todos (*)"]
        onAccepted: {
            var p = editor.toLocalPath(selectedFile)
            if (xmlModel.loadFromFile(p)) {
                editor.filePath = p
                editor.hasDocument = true
                editor.codeMode = false
                treeView.selectedId = -1
            }
        }
    }
    FileDialog {
        id: saveDialog
        title: "Salvar XML como"
        fileMode: FileDialog.SaveFile
        nameFilters: ["XML (*.xml)", "Todos (*)"]
        onAccepted: {
            var p = editor.toLocalPath(selectedFile)
            editor.syncFromCode()
            if (xmlModel.saveToFile(p)) {
                editor.filePath = p
                editor.hasDocument = true
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // ---------------- Toolbar (painel de leitura) ----------------
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 44
            color: Theme.editorToolbarBg

            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width; height: 1; color: Theme.line
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 3

                // ----- documento -----
                Image {
                    visible: editor.hasDocument
                    Layout.preferredWidth: 15; Layout.preferredHeight: 15
                    Layout.rightMargin: 3
                    source: Theme.icon("xml", 15, Theme.syntaxTag)
                }
                Text {
                    visible: editor.hasDocument
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: (xmlModel.modified ? "● " : "")
                          + (editor.filePath.length > 0 ? editor.filePath.split("/").pop() : "(novo)")
                    color: xmlModel.modified ? Theme.accent : Theme.ink
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    elide: Text.ElideMiddle
                }
                Item { Layout.fillWidth: true; visible: !editor.hasDocument }

                // ----- salvar como (única ação de arquivo nesta inspeção) -----
                IconButton { iconKind: "saveas"; iconColor: Theme.textMuted; iconSize: 16
                    implicitWidth: 28; implicitHeight: 28
                    tooltip: "Salvar como…"
                    enabled: editor.hasDocument
                    onClicked: saveDialog.open() }

                Rectangle {
                    Layout.preferredWidth: 1; Layout.preferredHeight: 18
                    Layout.leftMargin: 4; Layout.rightMargin: 4
                    color: Theme.line
                }

                // ----- grupo: leitura (depende do modo) -----
                IconButton { iconKind: "wrap"; iconSize: 16
                    implicitWidth: 28; implicitHeight: 28
                    visible: editor.codeMode
                    iconColor: editor.wrapCode ? Theme.accent : Theme.textMuted
                    tooltip: editor.wrapCode ? "Quebra de linha: ligada" : "Quebra de linha: desligada"
                    onClicked: editor.wrapCode = !editor.wrapCode }
                IconButton { iconKind: "copy"; iconColor: Theme.textMuted; iconSize: 15
                    implicitWidth: 28; implicitHeight: 28
                    visible: editor.codeMode
                    tooltip: "Copiar XML"
                    enabled: editor.hasDocument
                    onClicked: { codeArea.text = xmlModel.toXmlString(); codeArea.copyAll() } }
                IconButton { iconKind: "chevron"; iconColor: Theme.textMuted; iconSize: 14; iconRotation: 90
                    implicitWidth: 28; implicitHeight: 28
                    visible: !editor.codeMode
                    tooltip: "Expandir tudo"
                    onClicked: treeView.expandAll() }
                IconButton { iconKind: "chevron"; iconColor: Theme.textMuted; iconSize: 14
                    implicitWidth: 28; implicitHeight: 28
                    visible: !editor.codeMode
                    tooltip: "Recolher tudo"
                    onClicked: treeView.collapseAll() }

                Rectangle {
                    Layout.preferredWidth: 1; Layout.preferredHeight: 18
                    Layout.leftMargin: 4; Layout.rightMargin: 4
                    color: Theme.line
                }

                // segmented Árvore | Código
                Rectangle {
                    radius: Theme.radiusMd
                    color: Theme.bg
                    border.color: Theme.line
                    border.width: 1
                    implicitWidth: segRow.implicitWidth + 4
                    implicitHeight: 30

                    Row {
                        id: segRow
                        anchors.centerIn: parent
                        spacing: 2
                        padding: 2

                        Repeater {
                            model: [{ c: false, t: "Árvore" }, { c: true, t: "Código" }]
                            delegate: Rectangle {
                                required property var modelData
                                width: 70; height: 24
                                radius: Theme.radiusSm
                                color: editor.codeMode === modelData.c ? Theme.accent : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.t
                                    color: editor.codeMode === modelData.c ? "#ffffff" : Theme.textMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                }
                                TapHandler { onTapped: modelData.c ? editor.showCode() : editor.showTree() }
                            }
                        }
                    }
                }
            }
        }

        // ---------------- Estado vazio ----------------
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !editor.hasDocument

            EmptyState {
                anchors.centerIn: parent
                width: parent.width * 0.6
                message: "Nenhum documento aberto."
                hint: "Selecione um item na lateral, ou use Abrir na barra acima."
            }
        }

        // ---------------- Modo Árvore ----------------
        SplitView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: editor.hasDocument && !editor.codeMode
            orientation: Qt.Horizontal

            // Painel da árvore (somente leitura/navegação)
            XmlTreeView {
                id: treeView
                SplitView.fillWidth: true
                SplitView.minimumWidth: 240
                model: xmlModel
            }

            NodeInspector {
                SplitView.preferredWidth: 320
                SplitView.minimumWidth: 240
                xmlModel: xmlModel
                nodeId: editor.selectedId
            }
        }

        // ---------------- Modo Código ----------------
        XmlCodeEditor {
            id: codeArea
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: editor.hasDocument && editor.codeMode
            wrap: editor.wrapCode
        }
    }
}
