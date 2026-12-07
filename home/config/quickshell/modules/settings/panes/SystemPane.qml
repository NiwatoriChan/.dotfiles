import QtQuick 6.10
import QtQuick.Layouts 6.10
import QtQuick.Controls 6.10
import Quickshell
import Quickshell.Io
import "../../../services" as QsServices
import "../../../config" as QsConfig
import "../components"

ScrollView {
    id: root

    readonly property var pywal: QsServices.Pywal
    readonly property var usage: QsServices.SystemUsage
    readonly property string fontFamily: QsConfig.Config.appearance.fontFamily ?? "Inter"
    readonly property string qsDir: `${Quickshell.env("HOME")}/.dotfiles/home/config/quickshell`

    property string hostName: "..."
    property string kernelVersion: "..."
    property string osPrettyName: "NixOS"
    property string uptimeText: "..."

    clip: true
    contentWidth: availableWidth
    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

    Component.onCompleted: {
        usage.updateSysStats()
        usage.updateDisk()
        sysInfoProc.running = true
    }

    Process {
        id: sysInfoProc
        command: ["sh", "-c", "printf '%s\\n%s\\n%s\\n%s\\n' \"$(hostname)\" \"$(uname -r)\" \"$(grep -m1 '^PRETTY_NAME=' /etc/os-release | cut -d= -f2 | tr -d '\"')\" \"$(uptime -p)\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n")
                if (lines.length >= 1 && lines[0]) root.hostName = lines[0]
                if (lines.length >= 2 && lines[1]) root.kernelVersion = lines[1]
                if (lines.length >= 3 && lines[2]) root.osPrettyName = lines[2]
                if (lines.length >= 4 && lines[3]) root.uptimeText = lines[3]
            }
        }
    }

    ColumnLayout {
        width: root.availableWidth
        spacing: 14

        // Host Overview
        SettingsCard {
            title: "Host Information"
            subtitle: `${root.hostName} • ${root.osPrettyName}`
            icon: "󰌢"
            iconColor: pywal.primary

            SettingsRow {
                title: "Hostname"
                subtitle: root.hostName
                icon: "󰒋"
            }

            SettingsRow {
                title: "Kernel"
                subtitle: root.kernelVersion
                icon: "󰌽"
                iconColor: pywal.secondary
            }

            SettingsRow {
                title: "Uptime"
                subtitle: root.uptimeText
                icon: "󰥔"
                iconColor: pywal.info
            }
        }

        // Live Resource Metrics
        SettingsCard {
            title: "Live Resources"
            subtitle: "Real-time system telemetry"
            icon: "󰍛"
            iconColor: pywal.tertiary

            GridLayout {
                Layout.fillWidth: true
                columns: 3
                columnSpacing: 10
                rowSpacing: 10

                Repeater {
                    model: [
                        { label: "CPU",    value: `${Math.round(usage.cpuPerc * 100)}%`,  accent: pywal.primary },
                        { label: "Memory", value: `${Math.round(usage.memPerc * 100)}%`,  accent: pywal.secondary },
                        { label: "Disk",   value: `${Math.round(usage.diskPerc * 100)}%`, accent: pywal.tertiary }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 74
                        radius: 14
                        color: Qt.rgba(pywal.surfaceContainerHigh.r, pywal.surfaceContainerHigh.g, pywal.surfaceContainerHigh.b, 0.55)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.06)

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: modelData.value
                                font.family: root.fontFamily
                                font.pixelSize: 20
                                font.weight: Font.Bold
                                color: modelData.accent
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: modelData.label
                                font.family: root.fontFamily
                                font.pixelSize: 11
                                color: pywal.onSurfaceMuted
                            }
                        }
                    }
                }
            }
        }

        // Quickshell Maintenance
        SettingsCard {
            title: "Quickshell Maintenance"
            subtitle: "Reload shell or edit configuration files"
            icon: "󰑓"
            iconColor: pywal.warning

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                SettingsButton {
                    label: "Reload Quickshell"
                    icon: "󰑐"
                    variant: "primary"
                    onClicked: Quickshell.execDetached([`${root.qsDir}/reload-quickshell.sh`])
                }

                SettingsButton {
                    label: "Edit shell.json"
                    icon: "󰘦"
                    onClicked: Quickshell.execDetached(["zeditor", `${root.qsDir}/shell.json`])
                }

                SettingsButton {
                    label: "Edit hyprland.lua"
                    icon: "󰢱"
                    onClicked: Quickshell.execDetached(["zeditor", `${Quickshell.env("HOME")}/.dotfiles/home/config/hypr/hyprland.lua`])
                }
            }
        }
    }
}
