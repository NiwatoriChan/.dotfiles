import QtQuick 6.10
import QtQuick.Layouts 6.10
import QtQuick.Controls 6.10
import Quickshell
import "../../../services" as QsServices
import "../../../config" as QsConfig
import "../components"

ScrollView {
    id: root

    readonly property var pywal: QsServices.Pywal
    readonly property var config: QsConfig.Config
    readonly property string fontFamily: config.appearance.fontFamily ?? "Inter"

    clip: true
    contentWidth: availableWidth
    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

    ColumnLayout {
        width: root.availableWidth
        spacing: 14

        SettingsCard {
            title: "Wallpaper & Dynamic Theme"
            subtitle: "Colors automatically update across Quickshell via Pywal"
            icon: "󰸉"

            SettingsRow {
                title: "Wallpaper Picker"
                subtitle: "Choose a wallpaper and regenerate the Pywal Material 3 palette"
                icon: "󰋩"
                SettingsButton {
                    label: "Open Picker"
                    icon: "󰸉"
                    variant: "primary"
                    onClicked: Quickshell.execDetached(["quickshell", "ipc", "call", "wallpaper", "open"])
                }
            }

            // Semantic tokens preview
            GridLayout {
                Layout.fillWidth: true
                columns: 4
                rowSpacing: 8
                columnSpacing: 8

                Repeater {
                    model: [
                        { name: "Primary",   color: pywal.primary },
                        { name: "Secondary", color: pywal.secondary },
                        { name: "Tertiary",  color: pywal.tertiary },
                        { name: "Surface",   color: pywal.surfaceContainerHigh },
                        { name: "Success",   color: pywal.success },
                        { name: "Warning",   color: pywal.warning },
                        { name: "Error",     color: pywal.error },
                        { name: "Info",      color: pywal.info }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 46
                        radius: 12
                        color: Qt.rgba(pywal.surfaceDim.r, pywal.surfaceDim.g, pywal.surfaceDim.b, 0.55)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.06)

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 8

                            Rectangle {
                                Layout.preferredWidth: 24
                                Layout.preferredHeight: 24
                                radius: 8
                                color: modelData.color
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.14)
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.name
                                font.family: root.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: pywal.foreground
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }

            // Full 16-color Pywal strip
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                Repeater {
                    model: [
                        pywal.color0, pywal.color1, pywal.color2, pywal.color3,
                        pywal.color4, pywal.color5, pywal.color6, pywal.color7,
                        pywal.color8, pywal.color9, pywal.color10, pywal.color11,
                        pywal.color12, pywal.color13, pywal.color14, pywal.color15
                    ]

                    delegate: Rectangle {
                        required property color modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 20
                        radius: 6
                        color: modelData
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.08)
                    }
                }
            }
        }

        SettingsCard {
            title: "Typography"
            subtitle: "Saved directly to shell.json with live reload"
            icon: "󰛖"
            iconColor: pywal.secondary

            SettingsRow {
                title: "Interface Font"
                subtitle: `Current: ${config.appearance.fontFamily ?? "Inter"}`
                icon: "󰬴"
                iconColor: pywal.secondary

                SettingsSegmented {
                    currentValue: config.appearance.fontFamily ?? "Inter Variable"
                    options: [
                        { value: "Inter Variable", label: "Inter Var" },
                        { value: "Inter", label: "Inter" },
                        { value: "Noto Sans", label: "Noto Sans" },
                        { value: "JetBrainsMono Nerd Font", label: "JetBrains" }
                    ]
                    onSelected: val => config.setValue("appearance", "fontFamily", val)
                }
            }
        }

        SettingsCard {
            title: "Toolkit Appearance"
            subtitle: "External GTK & Qt theme tools"
            icon: "󰔎"
            iconColor: pywal.tertiary

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                SettingsButton {
                    label: "Qt6 Settings (qt6ct)"
                    icon: "󰏘"
                    onClicked: Quickshell.execDetached(["qt6ct"])
                }

                SettingsButton {
                    label: "Qt5 Settings (qt5ct)"
                    icon: "󰏘"
                    onClicked: Quickshell.execDetached(["qt5ct"])
                }

                SettingsButton {
                    label: "GTK Look (nwg-look)"
                    icon: "󰏗"
                    onClicked: Quickshell.execDetached(["nwg-look"])
                }
            }
        }
    }
}
