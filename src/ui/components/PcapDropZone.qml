import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import AtabaqueStudio

Item {
    id: zone

    signal browseRequested()
    signal fileDropped(url fileUrl)

    readonly property bool busy: atsc3Extractor.busy
    readonly property bool dragOver: dropArea.containsDrag
    readonly property bool hot: dragOver || (hover.hovered && !busy)

    function isPcapUrl(u) {
        var s = ("" + u).toLowerCase()
        return s.indexOf(".pcap") === s.length - 5 || s.indexOf(".pcapng") === s.length - 7
    }

    // fundo no drag-over
    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusCard
        color: zone.dragOver ? Theme.accentSoft : "transparent"
        Behavior on color { ColorAnimation { duration: 120 } }
    }

    // borda tracejada
    Canvas {
        id: dashedBorder
        anchors.fill: parent

        readonly property color strokeColor: zone.hot ? Theme.accent : Theme.line
        onStrokeColorChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            ctx.strokeStyle = String(strokeColor)
            ctx.lineWidth = 2
            ctx.setLineDash([7, 6])
            var r = Theme.radiusCard
            var x = 1, y = 1, w = width - 2, h = height - 2
            ctx.beginPath()
            ctx.moveTo(x + r, y)
            ctx.lineTo(x + w - r, y)
            ctx.arcTo(x + w, y, x + w, y + r, r)
            ctx.lineTo(x + w, y + h - r)
            ctx.arcTo(x + w, y + h, x + w - r, y + h, r)
            ctx.lineTo(x + r, y + h)
            ctx.arcTo(x, y + h, x, y + h - r, r)
            ctx.lineTo(x, y + r)
            ctx.arcTo(x, y, x + r, y, r)
            ctx.closePath()
            ctx.stroke()
        }
    }

    HoverHandler {
        id: hover
        cursorShape: zone.busy ? Qt.ArrowCursor : Qt.PointingHandCursor
    }
    TapHandler {
        enabled: !zone.busy
        onTapped: zone.browseRequested()
    }

    DropArea {
        id: dropArea
        anchors.fill: parent
        enabled: !zone.busy
        onDropped: (drop) => {
            if (drop.hasUrls && drop.urls.length > 0 && zone.isPcapUrl(drop.urls[0])) {
                drop.accept()
                zone.fileDropped(drop.urls[0])
            }
        }
    }

    // ----- Conteúdo -----
    ColumnLayout {
        anchors.centerIn: parent
        width: Math.min(parent.width - 64, 460)
        spacing: 10
        visible: !zone.busy

        Image {
            Layout.alignment: Qt.AlignHCenter
            width: 44
            height: 44
            source: Theme.icon("import", 44, zone.hot ? Theme.accent : Theme.textMuted)
            fillMode: Image.PreserveAspectFit
            smooth: true
        }

        Text {
            Layout.fillWidth: true
            text: "Insira uma captura PCAP"
            color: Theme.ink
            font.family: Theme.fontFamily
            font.pixelSize: 16
            font.weight: Font.DemiBold
            horizontalAlignment: Text.AlignHCenter
        }

        Text {
            Layout.fillWidth: true
            text: "Arraste um arquivo .pcap ou .pcapng aqui, ou clique para procurar."
            color: Theme.textMuted
            font.family: Theme.fontFamily
            font.pixelSize: 13
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
        }
    }

    // ----- Processando -----
    ColumnLayout {
        anchors.centerIn: parent
        width: Math.min(parent.width - 64, 460)
        spacing: 12
        visible: zone.busy

        BusyIndicator {
            Layout.alignment: Qt.AlignHCenter
            running: zone.busy
            implicitWidth: 36
            implicitHeight: 36
        }

        Text {
            Layout.fillWidth: true
            text: atsc3Extractor.status.length > 0 ? atsc3Extractor.status : "Processando captura…"
            color: Theme.textMuted
            font.family: Theme.fontFamily
            font.pixelSize: 13
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
        }
    }
}
