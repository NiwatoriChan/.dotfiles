import QtQuick 6.10
import QtQuick.Layouts 6.10
import "../../../services" as QsServices
import "../../../config" as QsConfig
import "../../../components/effects"

Rectangle {
    id: root

    // Array of { value, label, icon? }
    property var options: []
    property var currentValue: ""
    property color activeColor: pywal.primary
    property bool enabled: true

    signal selected(var value)

    readonly property var pywal: QsServices.Pywal
    readonly property string fontFamily: QsConfig.Config.appearance.fontFamily ?? "Inter"
    readonly property string iconFont: QsConfig.Config.appearance.materialIconFont ?? "Material Design Icons"

    implicitWidth: row.implicitWidth + 8
    implicitHeight: 36
    radius: 12
    color: Qt.rgba(pywal.surfaceDim.r, pywal.surfaceDim.g, pywal.surfaceDim.b, 0.72)
    border.width: 1
    border.color: Qt.rgba(1, 1, 1, 0.06)
    opacity: enabled ? 1.0 : 0.45

    RowLayout {
        id: row
        anchors.fill: parent
        anchors.margins: 4
        spacing: 4

        Repeater {
            model: root.options

            delegate: Rectangle {
                id: segBtn
                required property var modelData
                readonly property bool active: root.currentValue === modelData.value

                Layout.fillHeight: true
                implicitWidth: segContent.implicitWidth + 20
                radius: 8
                color: active
                    ? root.activeColor
                    : segMouse.containsMouse
                        ? Qt.rgba(pywal.foreground.r, pywal.foreground.g, pywal.foreground.b, 0.08)
                        : "transparent"

                Behavior on color {
                    ColorAnimation { duration: 160; easing.type: Easing.OutCubic }
                }

                RowLayout {
                    id: segContent
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        visible: (segBtn.modelData.icon ?? "").length > 0
                        text: segBtn.modelData.icon ?? ""
                        font.family: root.iconFont
                        font.pixelSize: 15
                        color: segBtn.active ? pywal.background : pywal.onSurfaceMuted
                    }

                    Text {
                        text: segBtn.modelData.label ?? String(segBtn.modelData.value)
                        font.family: root.fontFamily
                        font.pixelSize: 12
                        font.weight: segBtn.active ? Font.DemiBold : Font.Medium
                        color: segBtn.active ? pywal.background : pywal.foreground
                    }
                }

                MouseArea {
                    id: segMouse
                    anchors.fill: parent
                    enabled: root.enabled
                    hoverEnabled: true
                    cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.selected(segBtn.modelData.value)
                }
            }
        }
    }
}
