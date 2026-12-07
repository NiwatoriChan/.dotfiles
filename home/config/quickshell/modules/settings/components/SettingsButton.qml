import QtQuick 6.10
import QtQuick.Layouts 6.10
import "../../../services" as QsServices
import "../../../config" as QsConfig
import "../../../components/effects"

Rectangle {
    id: root

    property string label: ""
    property string icon: ""
    property string variant: "tonal" // "primary" | "tonal" | "danger" | "ghost"
    property bool enabled: true

    signal clicked()

    readonly property var pywal: QsServices.Pywal
    readonly property string fontFamily: QsConfig.Config.appearance.fontFamily ?? "Inter"
    readonly property string iconFont: QsConfig.Config.appearance.materialIconFont ?? "Material Design Icons"

    readonly property color baseBg: {
        if (variant === "primary") return pywal.primary
        if (variant === "danger") return Qt.rgba(pywal.error.r, pywal.error.g, pywal.error.b, 0.18)
        if (variant === "ghost") return "transparent"
        return Qt.rgba(pywal.surfaceContainerHigh.r, pywal.surfaceContainerHigh.g, pywal.surfaceContainerHigh.b, 0.85)
    }

    readonly property color hoverBg: {
        if (variant === "primary") return Qt.lighter(pywal.primary, 1.1)
        if (variant === "danger") return Qt.rgba(pywal.error.r, pywal.error.g, pywal.error.b, 0.28)
        if (variant === "ghost") return Qt.rgba(pywal.foreground.r, pywal.foreground.g, pywal.foreground.b, 0.08)
        return Qt.rgba(pywal.primary.r, pywal.primary.g, pywal.primary.b, 0.22)
    }

    readonly property color fgColor: {
        if (variant === "primary") return pywal.background
        if (variant === "danger") return pywal.error
        return pywal.foreground
    }

    implicitWidth: btnRow.implicitWidth + (label.length > 0 ? 24 : 16)
    implicitHeight: 36
    radius: 12
    color: btnMouse.containsMouse && enabled ? hoverBg : baseBg
    border.width: variant === "ghost" ? 0 : 1
    border.color: variant === "primary"
        ? "transparent"
        : variant === "danger"
            ? Qt.rgba(pywal.error.r, pywal.error.g, pywal.error.b, 0.35)
            : Qt.rgba(1, 1, 1, 0.08)
    opacity: enabled ? 1.0 : 0.45
    scale: btnMouse.pressed && enabled ? 0.95 : 1.0

    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: 100; easing.bezierCurve: Material3Anim.springGentle } }

    RowLayout {
        id: btnRow
        anchors.centerIn: parent
        spacing: 6

        Text {
            visible: root.icon.length > 0
            text: root.icon
            font.family: root.iconFont
            font.pixelSize: 16
            color: root.fgColor
        }

        Text {
            visible: root.label.length > 0
            text: root.label
            font.family: root.fontFamily
            font.pixelSize: 12
            font.weight: Font.Medium
            color: root.fgColor
        }
    }

    MouseArea {
        id: btnMouse
        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: true
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.clicked()
    }
}
