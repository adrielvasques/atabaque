import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import AtabaqueStudio

ApplicationWindow {
    id: root
    width: 1280
    height: 832
    minimumWidth: 1040
    minimumHeight: 660
    visible: true
    title: "Atabaque - Analisador TV 3.0"
    color: Theme.bg

    // Janela sem moldura: usamos barra de título própria, consistente com o app.
    flags: Qt.Window | Qt.FramelessWindowHint

    property int currentPage: 0
    readonly property bool maximized: root.visibility === Window.Maximized

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // ---------------- Barra de título própria ----------------
        Rectangle {
            id: titleBar
            Layout.fillWidth: true
            implicitHeight: 38
            color: Theme.topbarBg

            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width; height: 1; color: Theme.line
            }

            // arrastar para mover + duplo-clique para maximizar
            DragHandler {
                target: null
                onActiveChanged: if (active) root.startSystemMove()
            }
            TapHandler {
                onDoubleTapped: root.maximized ? root.showNormal() : root.showMaximized()
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 6
                spacing: 8

                Image {
                    Layout.preferredWidth: 18
                    Layout.preferredHeight: 18
                    source: "qrc:/assets/atabaque-icon.png"
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }
                Text {
                    text: "Atabaque Studio"
                    color: Theme.ink
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }

                Item { Layout.fillWidth: true }

                // ----- controles de janela -----
                Repeater {
                    model: [
                        { kind: "min" },
                        { kind: "max" },
                        { kind: "close" }
                    ]
                    delegate: Rectangle {
                        id: winBtn
                        required property var modelData
                        readonly property bool isClose: modelData.kind === "close"
                        Layout.preferredWidth: 44
                        Layout.preferredHeight: 38
                        color: btnHover.hovered
                               ? (isClose ? Theme.danger : Theme.hoverSoft)
                               : "transparent"

                        HoverHandler { id: btnHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            onTapped: {
                                if (winBtn.modelData.kind === "min") root.showMinimized()
                                else if (winBtn.modelData.kind === "max")
                                    root.maximized ? root.showNormal() : root.showMaximized()
                                else root.close()
                            }
                        }

                        readonly property color glyph: (isClose && btnHover.hovered)
                                                        ? "#ffffff" : Theme.textMuted

                        // minimizar: traço horizontal
                        Rectangle {
                            visible: winBtn.modelData.kind === "min"
                            anchors.centerIn: parent
                            width: 11; height: 1
                            color: winBtn.glyph
                        }
                        // maximizar/restaurar: quadrado (ou duplo quadrado)
                        Rectangle {
                            visible: winBtn.modelData.kind === "max"
                            anchors.centerIn: parent
                            width: 10; height: 10
                            color: "transparent"
                            border.color: winBtn.glyph
                            border.width: 1
                            radius: 1
                        }
                        // fechar: X
                        Item {
                            visible: winBtn.modelData.kind === "close"
                            anchors.centerIn: parent
                            width: 12; height: 12
                            Rectangle {
                                anchors.centerIn: parent
                                width: 15; height: 1.4
                                color: winBtn.glyph
                                rotation: 45
                            }
                            Rectangle {
                                anchors.centerIn: parent
                                width: 15; height: 1.4
                                color: winBtn.glyph
                                rotation: -45
                            }
                        }
                    }
                }
            }
        }

        // ---------------- Conteúdo ----------------
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            ModuleRail {
                Layout.fillHeight: true
                currentIndex: root.currentPage
                onModuleSelected: (index) => root.currentPage = index
            }

            StackLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                currentIndex: root.currentPage

                PcapAnalysisPage {}
                CapturePage {}
                EditorPage {}
                ParserPage {}
            }
        }

        StatusBar {
            Layout.fillWidth: true
        }
    }

    // ---------------- Alças de redimensionamento (bordas + cantos) ----------------
    Item {
        anchors.fill: parent
        visible: !root.maximized
        z: 9999

        property int m: 5  // espessura das bordas
        property int c: 12 // tamanho dos cantos

        // bordas
        MouseArea {
            height: parent.m; anchors { left: parent.left; right: parent.right; top: parent.top }
            cursorShape: Qt.SizeVerCursor
            onPressed: root.startSystemResize(Qt.TopEdge)
        }
        MouseArea {
            height: parent.m; anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            cursorShape: Qt.SizeVerCursor
            onPressed: root.startSystemResize(Qt.BottomEdge)
        }
        MouseArea {
            width: parent.m; anchors { top: parent.top; bottom: parent.bottom; left: parent.left }
            cursorShape: Qt.SizeHorCursor
            onPressed: root.startSystemResize(Qt.LeftEdge)
        }
        MouseArea {
            width: parent.m; anchors { top: parent.top; bottom: parent.bottom; right: parent.right }
            cursorShape: Qt.SizeHorCursor
            onPressed: root.startSystemResize(Qt.RightEdge)
        }
        // cantos
        MouseArea {
            width: parent.c; height: parent.c; anchors { top: parent.top; left: parent.left }
            cursorShape: Qt.SizeFDiagCursor
            onPressed: root.startSystemResize(Qt.TopEdge | Qt.LeftEdge)
        }
        MouseArea {
            width: parent.c; height: parent.c; anchors { top: parent.top; right: parent.right }
            cursorShape: Qt.SizeBDiagCursor
            onPressed: root.startSystemResize(Qt.TopEdge | Qt.RightEdge)
        }
        MouseArea {
            width: parent.c; height: parent.c; anchors { bottom: parent.bottom; left: parent.left }
            cursorShape: Qt.SizeBDiagCursor
            onPressed: root.startSystemResize(Qt.BottomEdge | Qt.LeftEdge)
        }
        MouseArea {
            width: parent.c; height: parent.c; anchors { bottom: parent.bottom; right: parent.right }
            cursorShape: Qt.SizeFDiagCursor
            onPressed: root.startSystemResize(Qt.BottomEdge | Qt.RightEdge)
        }
    }
}
