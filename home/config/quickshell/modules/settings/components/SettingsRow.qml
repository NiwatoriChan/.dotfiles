import QtQuick 6.10
import QtQuick.Layouts 6.10
import "../../../services" as QsServices
import "../../../config" as QsConfig

Rectangle {
    id: root

    property string title: ""
    property string subtitle: ""
    property string icon: ""
    property color iconColor: pywal.primary
    property bool clickable: false
    property bool showDivider: false
    default property alias control: controlSlot.data

    signal clicked()

    readonly property var pywal: QsServices.Pywal
    readonly property string fontFamily: QsConfig.Config.appearance.fontFamily ?? "Inter"
    readonly property string iconFont: QsConfig.Config.appearance.materialIconFont ?? "Material Design Icons"

    Layout.fillWidth: true
    implicitHeight: Math.max(52, rowLayout.implicitHeight + 16)
    radius: 14
    color: root.clickable && rowMouse.pressed
        ? Qt.rgba(pywal.foreground.r, pywal.foreground.g, pywal.foreground.b, 0.10)
        : root.clickable && rowMouse.containsMouse
            ? Qt.rgba(pywal.foreground.r, pywal.foreground.g, pywal.foreground.b, 0.06)
            : Qt.rgba(pywal.surfaceContainerHigh.r, pywal.surfaceContainerHigh.g, pywal.surfaceContainerHigh.b, 0.42)

    Behavior on color {
        ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
    }

    MouseArea {
        id: rowMouse
        anchors.fill: parent
        enabled: root.clickable
        hoverEnabled: root.clickable
        cursorShape: root.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.clicked()
    }

    RowLayout {
        id: rowLayout
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        anchors.topMargin: 8
        anchors.bottomMargin: 8
        spacing: 12

        Rectangle {
            visible: root.icon.length > 0
            Layout.preferredWidth: 34
            Layout.preferredHeight: 34
            radius: 10
            color: Qt.rgba(root.iconColor.r, root.iconColor.g, root.iconColor.b, 0.14)

            Text {
                anchors.centerIn: parent
                text: root.icon
                font.family: root.iconFont
                font.pixelSize: 18
                color: root.iconColor
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Text {
                Layout.fillWidth: true
                text: root.title
                font.family: root.fontFamily
                font.pixelSize: 13
                font.weight: Font.Medium
                color: pywal.foreground
                elide: Text.ElideRight
            }

            Text {
                visible: root.subtitle.length > 0
                Layout.fillWidth: true
                text: root.subtitle
                font.family: root.fontFamily
                font.pixelSize: 11
                color: pywal.onSurfaceMuted
                elide: Text.ElideRight
            }
        }

        RowLayout {
            id: controlSlot
            spacing: 8
            Layout.alignment: Qt.AlignVCenter
        }
    }
}
