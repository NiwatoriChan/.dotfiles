import QtQuick 6.10
import Quickshell
import qs.services
import "../../../components/effects"

Item {
    id: root

    implicitWidth: 32
    implicitHeight: 32

    Rectangle {
        id: buttonBg
        anchors.centerIn: parent
        width: 28
        height: 28
        radius: 14

        color: {
            if (mouseArea.pressed) return Qt.alpha(Pywal.primary, 0.28)
            if (mouseArea.containsMouse) return Qt.alpha(Pywal.primary, 0.16)
            return "transparent"
        }

        scale: mouseArea.pressed ? 0.92 : (mouseArea.containsMouse ? 1.05 : 1.0)

        Behavior on color {
            ColorAnimation {
                duration: Material3Anim.short3
                easing.type: Easing.OutCubic
            }
        }

        Behavior on scale {
            NumberAnimation {
                duration: Material3Anim.short3
                easing.type: Easing.OutCubic
            }
        }
    }

    Text {
        anchors.centerIn: parent
        text: "󰅌"
        font.family: "Material Design Icons"
        color: mouseArea.containsMouse ? Pywal.primary : Pywal.foreground
        font.pixelSize: 15
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: Quickshell.execDetached(["quickshell", "ipc", "call", "clipboard", "toggle"])
    }
}
