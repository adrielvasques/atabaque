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
                    text: "Editor de PCAP"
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
                    text: "Edição de XMLs de sinalização e geração de novas sessões"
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
                width: Math.min(Theme.contentMaxWidth, page.width - 56)
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 16

                DataListCard {
                    Layout.topMargin: 16
                    title: "Editor XML de Sinalização"
                    subtitle: "Escopo v1 para LLS/SLT/SLS/USBD/S-TSID/MPD/BALD."
                    preferredHeight: 280
                    modelSource: [
                        atsc3Extractor.editorStatus,
                        "Gerar nova sessão editada.",
                        "Reanalisar PCAP gerado para confirmar alterações."
                    ]
                    emptyMessage: "Editor ainda não disponível."
                }

                DataListCard {
                    title: "Fragmentos disponíveis"
                    subtitle: "Rode uma análise para preencher esta lista."
                    modelSource: atsc3Extractor.slsMappedFragments
                    preferredHeight: 360
                    emptyMessage: "Nenhum fragmento carregado."
                    emptyHint: "Processe um PCAP no Analisador para editar seus fragmentos."
                }
            }
        }
    }
}
