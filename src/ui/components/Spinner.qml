import QtQuick
import AtabaqueStudio

// Spinner circular próprio: anel de bolinhas accent que esvanecem (estilo
// clássico, bonito) e gira. Feito só com Rectangle + RotationAnimator num Item
// — renderização do scene graph sempre confiável (Canvas/Image não pintavam).
Item {
    id: spinner

    property color arcColor: Theme.accent
    property color trackColor: Theme.line  // mantido por compatibilidade
    property real lineWidth: 2.5           // mantido por compatibilidade
    property int period: 900
    readonly property int dots: 8

    implicitWidth: 22
    implicitHeight: 22

    Item {
        id: rotor
        anchors.fill: parent

        Repeater {
            model: spinner.dots
            delegate: Item {
                required property int index
                anchors.fill: parent
                rotation: index * (360 / spinner.dots)
                Rectangle {
                    readonly property real d: Math.max(2.5, spinner.width * 0.17)
                    width: d
                    height: d
                    radius: d / 2
                    color: spinner.arcColor
                    opacity: (parent.index + 1) / spinner.dots
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 1
                }
            }
        }

        RotationAnimator on rotation {
            from: 0
            to: 360
            duration: spinner.period
            loops: Animation.Infinite
            running: spinner.visible
        }
    }
}
