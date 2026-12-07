import QtQuick 6.10
import "../../../services" as QsServices
import "../../../components/effects"

Item {
    id: root

    property bool checked: false
    property bool enabled: true
    property color activeColor: pywal.primary

    signal toggled(bool value)

    readonly property var pywal: QsServices.Pywal

    implicitWidth: 48
    implicitHeight: 28
    opacity: enabled ? 1.0 : 0.45

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: root.checked
            ? root.activeColor
            : Qt.rgba(pywal.foreground.r, pywal.foreground.g, pywal.foreground.b, 0.16)
        border.width: root.checked ? 0 : 1
        border.color: Qt.rgba(pywal.outline.r, pywal.outline.g, pywal.outline.b, 0.35)

        Behavior on color {
            ColorAnimation { duration: 180; easing.type: Easing.OutCubic }
        }

        Rectangle {
            id: thumb
            width: root.checked ? 20 : 16
            height: width
            radius: width / 2
            anchors.verticalCenter: parent.verticalCenter
            x: root.checked ? parent.width - width - 4 : 6
            color: root.checked ? pywal.background : pywal.foreground

            Behavior on x {
                NumberAnimation { duration: 220; easing.bezierCurve: Material3Anim.springBounce }
            }
            Behavior on width {
                NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
            }
            Behavior on color {
                ColorAnimation { duration: 160 }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.enabled
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.toggled(!root.checked)
    }
}
