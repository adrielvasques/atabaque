import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import AtabaqueStudio

Item {
    id: page

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // ----- Utility bar -----
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 44
            color: Theme.bg

            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Theme.line
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 12

                Text {
                    text: "Parser de Aplicações"
                    color: Theme.ink
                    font.family: Theme.fontFamily
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                }

                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 18
                    color: Theme.line
                }

                Text {
                    Layout.fillWidth: true
                    text: "Classificação de sinalização, DASH, NRT e aplicações por BALD"
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }
            }
        }

        // ----- Conteúdo -----
        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: availableWidth

            ColumnLayout {
                width: Math.min(Theme.contentWideWidth, page.width - 56)
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 16

                GridLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 16
                    columns: 2
                    columnSpacing: 16
                    rowSpacing: 16

                    DataListCard {
                        title: "Aplicações por BALD"
                        subtitle: "Aplicação só é classificada quando há BALD."
                        modelSource: atsc3Extractor.applicationInfos
                        preferredHeight: 330
                        emptyMessage: "Nenhuma aplicação classificada."
                    }
                    DataListCard {
                        title: "NRT"
                        subtitle: "Sem BALD, NRT permanece artefato."
                        modelSource: atsc3Extractor.nrtArtifacts
                        preferredHeight: 330
                        emptyMessage: "Nenhum artefato NRT."
                    }
                    DataListCard {
                        title: "ROUTE/DASH"
                        subtitle: "Resumo técnico audiovisual."
                        modelSource: atsc3Extractor.routeDashSummary
                        preferredHeight: 360
                        mono: true
                        emptyMessage: "Nenhum fluxo ROUTE/DASH."
                    }
                    DataListCard {
                        title: "Payloads XML"
                        subtitle: "JSON: <saída>/signaling-payloads.json"
                        preferredHeight: 360
                        modelSource: [
                            atsc3Extractor.outputDir.length > 0
                                ? atsc3Extractor.outputDir + "/signaling-payloads.json"
                                : "Rode uma análise para gerar o JSON."
                        ]
                        mono: true
                    }
                }

                Item { Layout.preferredHeight: 16 }
            }
        }
    }
}
