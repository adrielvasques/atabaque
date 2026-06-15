import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import AtabaqueStudio

Rectangle {
    id: analyzer

    radius: Theme.radiusCard
    color: Theme.cardBg
    border.color: Theme.line
    border.width: 1
    clip: true

    property var allItems: []
    property var view: []
    property var current: null
    property string filterText: ""
    property string activeTab: "LLS"

    readonly property var tabs: [
        { g: "LLS", t: "LLS" },
        { g: "SLS", t: "SLS" },
        { g: "ROUTE/DASH", t: "ROUTE" }
    ]

    function countFor(group) {
        var n = 0
        for (var i = 0; i < allItems.length; i++)
            if (allItems[i].group === group) n++
        return n
    }

    // Estado de colapso das pastas (default: colapsado).
    property var collapsed: ({})

    function folderRank(folder) {
        var m = folder.match(/(\d+)/)
        if (folder.indexOf("Grupo") === 0) return m ? parseInt(m[1]) : 0
        if (folder === "Geral") return 1000000000
        return m ? (1000 + parseInt(m[1])) : 500000
    }

    function toggleGroup(key) {
        // Preserva a rolagem: trocar o array do model faz a ListView voltar ao topo.
        var prevY = masterList.contentY
        var c = {}
        for (var k in collapsed) c[k] = collapsed[k]
        var isCol = collapsed[key] !== false   // default colapsado
        c[key] = !isCol
        collapsed = c
        applyFilter()
        masterList.contentY = prevY
        Qt.callLater(function () { masterList.contentY = prevY })
    }

    onCurrentChanged: {
        if (current) {
            var abs = current.path && current.path.length > 0
                ? (atsc3Extractor.outputDir.length > 0 ? atsc3Extractor.outputDir + "/" + current.path : "")
                : ""
            editor.loadDocument(current.xml, abs)
        }
    }

    // Ordena: grupos LLS primeiro (por group_id), depois SLS, depois ROUTE/DASH.
    function sortRank(item) {
        if (item.group === "LLS")
            return 1000 + ((item.llsGroupId !== undefined && item.llsGroupId !== null) ? item.llsGroupId : 0)
        if (item.group === "SLS")
            return 100000
        return 200000
    }

    function classify(family, name) {
        if (family === "lls")
            return "LLS"
        var n = (name || "").toLowerCase()
        if (n === "mpd" || n === "stsid" || n === "s-tsid" || n === "usbd")
            return "ROUTE/DASH"
        return "SLS"
    }

    function rebuild() {
        var out = []
        try {
            var raw = atsc3Extractor.signalingPayloadJson
            if (raw && raw.length > 0) {
                var doc = JSON.parse(raw)
                var lls = doc.llsTables || []
                for (var i = 0; i < lls.length; i++) {
                    var t = lls[i]
                    var gid = (t.llsGroupId !== undefined && t.llsGroupId !== null) ? t.llsGroupId : 0
                    out.push({
                        group: "LLS",
                        folder: "Grupo " + gid,
                        name: (t.name || "lls").toUpperCase(),
                        description: t.description || "",
                        tableId: t.tableId || "",
                        llsGroupId: t.llsGroupId,
                        llsTableVersion: t.llsTableVersion,
                        serviceContextId: t.serviceContextId || "",
                        path: t.path || "",
                        xml: t.xmlPayload || ""
                    })
                }
                var sls = doc.slsFragments || []
                for (var j = 0; j < sls.length; j++) {
                    var f = sls[j]
                    var grp = classify("sls", f.name)
                    var svc = f.serviceContextId || ""
                    out.push({
                        group: grp,
                        folder: svc.length > 0 ? ("Serviço " + svc) : "Geral",
                        name: (f.name || "sls").toUpperCase(),
                        description: f.description || "",
                        tableId: "",
                        llsGroupId: undefined,
                        llsTableVersion: undefined,
                        serviceContextId: f.serviceContextId || "",
                        path: f.path || "",
                        xml: f.xmlPayload || ""
                    })
                }
            }
        } catch (e) {
            console.warn("XmlAnalyzer: falha ao parsear signalingPayloadJson:", e)
        }

        out.sort(function (a, b) {
            var ra = analyzer.sortRank(a)
            var rb = analyzer.sortRank(b)
            if (ra !== rb) return ra - rb
            return a.name.localeCompare(b.name)
        })

        allItems = out
        current = null

        // default: primeira aba com itens
        if (countFor(activeTab) === 0) {
            for (var k = 0; k < tabs.length; k++) {
                if (countFor(tabs[k].g) > 0) { activeTab = tabs[k].g; break }
            }
        }

        applyFilter()
    }

    // Monta a "view" achatada: linha de pasta (group) + itens (item) quando expandida.
    function applyFilter() {
        var f = filterText.toLowerCase()
        var filtered = allItems.filter(function (it) {
            if (it.group !== activeTab)
                return false
            if (!f)
                return true
            var hay = (it.name + " " + it.serviceContextId + " "
                       + it.path + " " + it.tableId).toLowerCase()
            return hay.indexOf(f) >= 0
        })

        var byFolder = ({})
        var order = []
        for (var i = 0; i < filtered.length; i++) {
            var fol = filtered[i].folder
            if (!byFolder[fol]) { byFolder[fol] = []; order.push(fol) }
            byFolder[fol].push(filtered[i])
        }
        order.sort(function (a, b) {
            var d = analyzer.folderRank(a) - analyzer.folderRank(b)
            return d !== 0 ? d : a.localeCompare(b)
        })

        var rows = []
        for (var o = 0; o < order.length; o++) {
            var folder = order[o]
            var key = activeTab + "|" + folder
            var isCol = f.length > 0 ? false : (collapsed[key] !== false)
            rows.push({ kind: "group", folder: folder, key: key,
                        count: byFolder[folder].length, collapsed: isCol })
            if (!isCol) {
                var items = byFolder[folder]
                for (var j = 0; j < items.length; j++)
                    rows.push({ kind: "item", item: items[j] })
            }
        }
        view = rows

        // mantém seleção válida
        if (current) {
            var stillThere = false
            for (var c = 0; c < filtered.length; c++)
                if (filtered[c] === current) { stillThere = true; break }
            if (!stillThere) current = null
        }
    }

    Connections {
        target: atsc3Extractor
        function onAnalysisChanged() { analyzer.rebuild() }
    }
    Component.onCompleted: rebuild()

    SplitView {
        anchors.fill: parent
        anchors.margins: 1
        orientation: Qt.Horizontal

        handle: Rectangle {
            implicitWidth: 5
            color: SplitHandle.hovered || SplitHandle.pressed ? Theme.accentSoft : "transparent"
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 1
                height: parent.height
                color: Theme.line
            }
        }

        // ----- Master: navegação (LLS/SLS por grupo) -----
        Rectangle {
            SplitView.preferredWidth: 320
            SplitView.minimumWidth: 260
            SplitView.maximumWidth: 480
            color: Theme.bg

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                // abas: LLS · SLS · ROUTE
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 38
                    color: Theme.editorToolbarBg

                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width; height: 1; color: Theme.line
                    }

                    Row {
                        anchors.fill: parent

                        Repeater {
                            model: analyzer.tabs
                            delegate: Item {
                                id: tabItem
                                required property var modelData
                                width: parent.width / 3
                                height: parent.height
                                readonly property bool act: analyzer.activeTab === modelData.g
                                readonly property int cnt: analyzer.countFor(modelData.g)

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: tabItem.modelData.t
                                        color: tabItem.act ? Theme.accent : Theme.textMuted
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                    }
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: tabItem.cnt > 0
                                        radius: height / 2
                                        color: tabItem.act ? Theme.accentSoft : Theme.line
                                        implicitWidth: cntText.implicitWidth + 10
                                        implicitHeight: 16
                                        Text {
                                            id: cntText
                                            anchors.centerIn: parent
                                            text: tabItem.cnt
                                            color: tabItem.act ? Theme.accentDark : Theme.textMuted
                                            font.family: Theme.monoFamily
                                            font.pixelSize: 10
                                            font.weight: Font.Bold
                                        }
                                    }
                                }

                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: tabItem.width - 16
                                    height: 2
                                    color: Theme.accent
                                    visible: tabItem.act
                                }

                                HoverHandler { cursorShape: Qt.PointingHandCursor }
                                TapHandler {
                                    onTapped: {
                                        analyzer.activeTab = tabItem.modelData.g
                                        analyzer.applyFilter()
                                    }
                                }
                            }
                        }
                    }
                }

                AppTextField {
                    id: searchField
                    Layout.fillWidth: true
                    Layout.margins: 12
                    Layout.bottomMargin: 10
                    topPadding: 7
                    bottomPadding: 7
                    placeholderText: "Filtrar por nome, serviço, caminho…"
                    onTextChanged: {
                        analyzer.filterText = text
                        analyzer.applyFilter()
                    }
                }

                // lista + empty state sobreposto
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    EmptyState {
                        anchors.centerIn: parent
                        width: Math.min(parent.width - 48, 230)
                        visible: analyzer.allItems.length === 0
                        message: "Nenhuma sinalização carregada."
                        hint: "Selecione um PCAP para listar a sinalização."
                    }

                    ListView {
                        id: masterList
                        anchors.fill: parent
                        clip: true
                        visible: analyzer.allItems.length > 0
                        model: analyzer.view
                        currentIndex: -1
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        delegate: Item {
                            id: rowItem
                            required property var modelData
                            readonly property bool isGroup: modelData.kind === "group"
                            readonly property var it: modelData.item
                            width: ListView.view.width
                            implicitHeight: isGroup ? 30 : 28

                            // ---------- Pasta ----------
                            Rectangle {
                                anchors.fill: parent
                                visible: rowItem.modelData.kind === "group"
                                color: gHover.hovered ? Theme.rowHover : "transparent"

                                HoverHandler { id: gHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: analyzer.toggleGroup(rowItem.modelData.key) }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 12
                                    spacing: 8

                                    Image {
                                        Layout.preferredWidth: 12
                                        Layout.preferredHeight: 12
                                        source: Theme.icon("chevron", 12, Theme.textMuted)
                                        rotation: rowItem.modelData.collapsed ? 0 : 90
                                        Behavior on rotation { NumberAnimation { duration: 110 } }
                                    }
                                    Image {
                                        Layout.preferredWidth: 15
                                        Layout.preferredHeight: 15
                                        source: Theme.icon("folder", 15, Theme.accent)
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: rowItem.modelData.folder || ""
                                        color: Theme.ink
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        text: rowItem.modelData.count === undefined ? "" : ("" + rowItem.modelData.count)
                                        color: Theme.textMuted
                                        font.family: Theme.monoFamily
                                        font.pixelSize: 11
                                    }
                                }
                            }

                            // ---------- Item (folha) ----------
                            Rectangle {
                                anchors.fill: parent
                                visible: rowItem.modelData.kind === "item"
                                color: rowItem.it && analyzer.current === rowItem.it ? Theme.selectionBg
                                       : iHover.hovered ? Theme.rowHover : "transparent"

                                HoverHandler { id: iHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: if (rowItem.it) analyzer.current = rowItem.it }

                                // caminho completo via tooltip (não polui a linha)
                                ToolTip.text: rowItem.it ? (rowItem.it.path || "") : ""
                                ToolTip.visible: !!(iHover.hovered && rowItem.it
                                                 && rowItem.it.path && rowItem.it.path.length > 0)
                                ToolTip.delay: 600

                                // barra de seleção
                                Rectangle {
                                    anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                                    width: 2; color: Theme.accent
                                    visible: !!rowItem.it && analyzer.current === rowItem.it
                                }
                                // guia de indentação (alinhada sob o chevron da pasta)
                                Rectangle {
                                    x: 19; width: 1
                                    anchors.top: parent.top; anchors.bottom: parent.bottom
                                    color: Theme.line
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 30
                                    anchors.rightMargin: 12
                                    spacing: 7

                                    Image {
                                        Layout.preferredWidth: 14
                                        Layout.preferredHeight: 14
                                        source: Theme.icon("xml", 14, Theme.syntaxTag)
                                    }
                                    Text {
                                        text: rowItem.it ? rowItem.it.name : ""
                                        color: Theme.ink
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                        Layout.maximumWidth: 150
                                    }
                                    // tag do table_id
                                    Rectangle {
                                        visible: !!(rowItem.it && rowItem.it.tableId && rowItem.it.tableId.length > 0)
                                        radius: Theme.radiusSm
                                        color: Theme.iconBg
                                        border.color: Theme.iconBorder
                                        border.width: 1
                                        implicitWidth: tidText.implicitWidth + 10
                                        implicitHeight: 17
                                        Text {
                                            id: tidText
                                            anchors.centerIn: parent
                                            text: rowItem.it ? rowItem.it.tableId : ""
                                            color: Theme.textMuted
                                            font.family: Theme.monoFamily
                                            font.pixelSize: 10
                                            font.weight: Font.Bold
                                        }
                                    }
                                    Item { Layout.fillWidth: true }
                                }
                            }
                        }
                    }
                }
            }
        }

        // ----- Centro/direita: editor -----
        XmlEditor {
            id: editor
            SplitView.fillWidth: true
            SplitView.minimumWidth: 420
            border.width: 0
            radius: 0
        }
    }
}
