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
    property string cpuModel: "..."
    property string archName: "..."
    property string totalMem: "..."
    property string qsVersion: "..."
    property string hyprVersion: "..."
    property bool copiedInfo: false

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
        command: ["sh", "-c", "printf '%s\\n%s\\n%s\\n%s\\n%s\\n%s\\n%s\\n%s\\n%s\\n' \"$(hostname)\" \"$(uname -r)\" \"$(grep -m1 '^PRETTY_NAME=' /etc/os-release | cut -d= -f2 | tr -d '\"')\" \"$(uptime -p)\" \"$(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2- | sed 's/^ *//')\" \"$(uname -m)\" \"$(free -h | awk '/^Mem:/ {print $2}')\" \"$(quickshell --version 2>/dev/null | head -n1)\" \"$(hyprctl version -j 2>/dev/null | jq -r '.tag // empty' 2>/dev/null)\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n")
                if (lines.length >= 1 && lines[0]) root.hostName = lines[0]
                if (lines.length >= 2 && lines[1]) root.kernelVersion = lines[1]
                if (lines.length >= 3 && lines[2]) root.osPrettyName = lines[2]
                if (lines.length >= 4 && lines[3]) root.uptimeText = lines[3]
                if (lines.length >= 5 && lines[4]) root.cpuModel = lines[4]
                if (lines.length >= 6 && lines[5]) root.archName = lines[5]
                if (lines.length >= 7 && lines[6]) root.totalMem = lines[6]
                if (lines.length >= 8 && lines[7]) root.qsVersion = lines[7]
                if (lines.length >= 9 && lines[8]) root.hyprVersion = lines[8]
            }
        }
    }

    Timer {
        id: copiedResetTimer
        interval: 2000
        repeat: false
        onTriggered: root.copiedInfo = false
    }

    function copySystemInfo() {
        const summary = [
            `OS: ${root.osPrettyName} (${root.archName})`,
            `Host: ${root.hostName}`,
            `Kernel: ${root.kernelVersion}`,
            `CPU: ${root.cpuModel}`,
            `Memory: ${root.totalMem}`,
            `Hyprland: ${root.hyprVersion || "N/A"}`,
            `QuickShell: ${root.qsVersion || "N/A"}`,
            `Uptime: ${root.uptimeText}`
        ].join("\n")
        Quickshell.execDetached(["sh", "-c", "printf '%s\\n' \"$1\" | wl-copy", "sh", summary])
        root.copiedInfo = true
        copiedResetTimer.restart()
    }

    ColumnLayout {
        width: root.availableWidth
        spacing: 14

        // About Hero Card
        SettingsCard {
            title: root.osPrettyName
            subtitle: `${root.hostName} • ${root.archName}`
            icon: "󱄅"
            iconColor: pywal.primary

            SettingsRow {
                title: "CPU"
                subtitle: root.cpuModel
                icon: "󰍛"
                iconColor: pywal.primary
            }

            SettingsRow {
                title: "Memory"
                subtitle: root.totalMem
                icon: "󰘚"
                iconColor: pywal.secondary
            }

            SettingsRow {
                title: "Kernel"
                subtitle: root.kernelVersion
                icon: "󰌽"
                iconColor: pywal.tertiary
            }

            SettingsRow {
                title: "Compositor"
                subtitle: root.hyprVersion ? `Hyprland ${root.hyprVersion}` : "Hyprland"
                icon: "󰖯"
                iconColor: pywal.info
            }

            SettingsRow {
                title: "Shell"
                subtitle: root.qsVersion || "QuickShell"
                icon: "󰆍"
                iconColor: pywal.primary
            }

            SettingsRow {
                title: "Uptime"
                subtitle: root.uptimeText
                icon: "󰥔"
                iconColor: pywal.warning
            }

            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                SettingsButton {
                    label: root.copiedInfo ? "Copied!" : "Copy System Info"
                    icon: root.copiedInfo ? "󰄬" : "󰅌"
                    variant: root.copiedInfo ? "primary" : "default"
                    onClicked: root.copySystemInfo()
                }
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
