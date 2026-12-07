import QtQuick 6.10
import QtQuick.Layouts 6.10
import QtQuick.Controls 6.10
import "../../../services" as QsServices
import "../../../config" as QsConfig
import "../components"

ScrollView {
    id: root

    readonly property var pywal: QsServices.Pywal
    readonly property var config: QsConfig.Config
    readonly property var notifs: QsServices.Notifs

    clip: true
    contentWidth: availableWidth
    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

    ColumnLayout {
        width: root.availableWidth
        spacing: 14

        // Notifications
        SettingsCard {
            title: "Notifications"
            subtitle: "Popup geometry, timeout & Do Not Disturb (live shell.json)"
            icon: "󰂚"
            iconColor: pywal.primary

            SettingsRow {
                title: "Do Not Disturb"
                subtitle: notifs.dnd ? "Notification popups silenced" : "Showing incoming popups"
                icon: "󰂛"
                iconColor: notifs.dnd ? pywal.warning : pywal.onSurfaceMuted

                SettingsSwitch {
                    checked: notifs.dnd
                    activeColor: pywal.warning
                    onToggled: notifs.toggleDnd()
                }
            }

            SettingsRow {
                title: "Popup Width"
                subtitle: "Width of floating notification cards in pixels"
                icon: "󰘖"

                SettingsSlider {
                    Layout.preferredWidth: 260
                    from: 260
                    to: 480
                    stepSize: 10
                    suffix: "px"
                    value: config.notifications.popupWidth ?? 340
                    onMoved: val => config.setValue("notifications", "popupWidth", Math.round(val))
                }
            }

            SettingsRow {
                title: "Max Visible Popups"
                subtitle: "Maximum stacked notifications shown at once"
                icon: "󰌨"

                SettingsSegmented {
                    currentValue: config.notifications.maxVisible ?? 5
                    options: [
                        { value: 3, label: "3" },
                        { value: 5, label: "5" },
                        { value: 7, label: "7" },
                        { value: 10, label: "10" }
                    ]
                    onSelected: val => config.setValue("notifications", "maxVisible", val)
                }
            }

            SettingsRow {
                title: "Default Timeout"
                subtitle: "Auto-dismiss delay for standard notifications"
                icon: "󰔟"

                SettingsSlider {
                    Layout.preferredWidth: 260
                    from: 2000
                    to: 15000
                    stepSize: 500
                    suffix: "ms"
                    value: config.notifications.timeoutMs ?? 7000
                    onMoved: val => config.setValue("notifications", "timeoutMs", Math.round(val))
                }
            }
        }

        // OSD
        SettingsCard {
            title: "On-Screen Display (OSD)"
            subtitle: "Volume and brightness popup duration"
            icon: "󰕾"
            iconColor: pywal.secondary

            SettingsRow {
                title: "Volume OSD Timeout"
                subtitle: "How long the volume indicator stays visible"
                icon: "󰕾"
                iconColor: pywal.secondary

                SettingsSlider {
                    Layout.preferredWidth: 260
                    from: 800
                    to: 5000
                    stepSize: 200
                    suffix: "ms"
                    accentColor: pywal.secondary
                    value: config.osd.volumeTimeoutMs ?? 2000
                    onMoved: val => config.setValue("osd", "volumeTimeoutMs", Math.round(val))
                }
            }

            SettingsRow {
                title: "Brightness OSD Timeout"
                subtitle: "How long the brightness indicator stays visible"
                icon: "󰃠"
                iconColor: pywal.warning

                SettingsSlider {
                    Layout.preferredWidth: 260
                    from: 800
                    to: 5000
                    stepSize: 200
                    suffix: "ms"
                    accentColor: pywal.warning
                    value: config.osd.brightnessTimeoutMs ?? 2000
                    onMoved: val => config.setValue("osd", "brightnessTimeoutMs", Math.round(val))
                }
            }
        }

        // Launcher & Overlays
        SettingsCard {
            title: "Launcher & Overlays"
            subtitle: "Customize launcher sizing and optional panels"
            icon: "󰀻"
            iconColor: pywal.tertiary

            SettingsRow {
                title: "Launcher Width"
                subtitle: "Width of the application launcher modal"
                icon: "󰘖"
                iconColor: pywal.tertiary

                SettingsSlider {
                    Layout.preferredWidth: 260
                    from: 480
                    to: 900
                    stepSize: 20
                    suffix: "px"
                    accentColor: pywal.tertiary
                    value: config.launcher.width ?? 640
                    onMoved: val => config.setValue("launcher", "width", Math.round(val))
                }
            }

            SettingsRow {
                title: "Max Launcher Results"
                subtitle: "Number of items shown in search results"
                icon: "󰉹"
                iconColor: pywal.tertiary

                SettingsSegmented {
                    currentValue: config.launcher.maxResults ?? 10
                    activeColor: pywal.tertiary
                    options: [
                        { value: 6, label: "6" },
                        { value: 8, label: "8" },
                        { value: 10, label: "10" },
                        { value: 14, label: "14" }
                    ]
                    onSelected: val => config.setValue("launcher", "maxResults", val)
                }
            }

            SettingsRow {
                title: "Enable Calendar Dashboard"
                subtitle: "Allow opening the top-center calendar dashboard"
                icon: "󰃭"

                SettingsSwitch {
                    checked: config.dashboard.enabled ?? true
                    onToggled: val => config.setValue("dashboard", "enabled", val)
                }
            }

            SettingsRow {
                title: "Enable Sidebar"
                subtitle: "Toggle legacy sidebar module availability"
                icon: "󰯌"

                SettingsSwitch {
                    checked: config.sidebar.enabled ?? false
                    onToggled: val => config.setValue("sidebar", "enabled", val)
                }
            }
        }
    }
}
