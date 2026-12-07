import QtQuick 6.10
import QtQuick.Layouts 6.10
import QtQuick.Controls 6.10
import "../../../services" as QsServices
import "../../../config" as QsConfig

RowLayout {
    id: root

    property real from: 0
    property real to: 100
    property real stepSize: 1
    property real value: 0
    property string suffix: "%"
    property string icon: ""
    property color accentColor: pywal.primary
    property bool enabled: true

    signal moved(real newValue)
    signal iconClicked()

    readonly property var pywal: QsServices.Pywal
    readonly property string fontFamily: QsConfig.Config.appearance.fontFamily ?? "Inter"
    readonly property string iconFont: QsConfig.Config.appearance.materialIconFont ?? "Material Design Icons"

    Layout.fillWidth: true
    spacing: 12
    opacity: enabled ? 1.0 : 0.45

    Rectangle {
        visible: root.icon.length > 0
        Layout.preferredWidth: 32
        Layout.preferredHeight: 32
        radius: 10
        color: iconMouse.containsMouse
            ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.20)
            : Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.12)

        Text {
            anchors.centerIn: parent
            text: root.icon
            font.family: root.iconFont
            font.pixelSize: 18
            color: root.accentColor
        }

        MouseArea {
            id: iconMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.iconClicked()
        }
    }

    Slider {
        id: slider
        Layout.fillWidth: true
        from: root.from
        to: root.to
        stepSize: root.stepSize
        value: root.value
        enabled: root.enabled

        onMoved: root.moved(value)

        background: Rectangle {
            x: slider.leftPadding
            y: slider.topPadding + slider.availableHeight / 2 - height / 2
            width: slider.availableWidth
            height: 6
            radius: 3
            color: Qt.rgba(pywal.foreground.r, pywal.foreground.g, pywal.foreground.b, 0.12)

            Rectangle {
                width: slider.visualPosition * parent.width
                height: parent.height
                radius: 3
                color: root.accentColor
            }
        }

        handle: Rectangle {
            x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
            y: slider.topPadding + slider.availableHeight / 2 - height / 2
            width: slider.pressed ? 20 : 18
            height: width
            radius: width / 2
            color: pywal.foreground
            border.color: root.accentColor
            border.width: 2

            Behavior on width { NumberAnimation { duration: 100 } }
        }
    }

    Text {
        Layout.preferredWidth: 58
        horizontalAlignment: Text.AlignRight
        text: `${Math.round(slider.value)}${root.suffix}`
        font.family: root.fontFamily
        font.pixelSize: 12
        font.weight: Font.Medium
        color: pywal.foreground
    }
}
