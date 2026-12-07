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
    default property alias content: bodyLayout.data

    readonly property var pywal: QsServices.Pywal
    readonly property string fontFamily: QsConfig.Config.appearance.fontFamily ?? "Inter"
    readonly property string iconFont: QsConfig.Config.appearance.materialIconFont ?? "Material Design Icons"

    Layout.fillWidth: true
    implicitHeight: mainLayout.implicitHeight + 32
    radius: 20
    color: Qt.rgba(pywal.surfaceContainer.r, pywal.surfaceContainer.g, pywal.surfaceContainer.b, 0.56)
    border.width: 1
    border.color: Qt.rgba(1, 1, 1, 0.06)

    ColumnLayout {
        id: mainLayout
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            visible: root.title.length > 0 || root.subtitle.length > 0

            Rectangle {
                visible: root.icon.length > 0
                Layout.preferredWidth: 32
                Layout.preferredHeight: 32
                radius: 10
                color: Qt.rgba(root.iconColor.r, root.iconColor.g, root.iconColor.b, 0.16)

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
                    visible: root.title.length > 0
                    Layout.fillWidth: true
                    text: root.title
                    font.family: root.fontFamily
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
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
        }

        ColumnLayout {
            id: bodyLayout
            Layout.fillWidth: true
            spacing: 10
        }
    }
}
