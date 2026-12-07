import QtQuick 6.10
import QtQuick.Layouts 6.10
import QtQuick.Controls 6.10
import Quickshell
import "../../../services" as QsServices
import "../components"

ScrollView {
    id: root

    readonly property var pywal: QsServices.Pywal
    readonly property var powerProfiles: QsServices.PowerProfiles
    readonly property var gamingMode: QsServices.GamingMode
    readonly property var idleInhibitor: QsServices.IdleInhibitor
    readonly property var brightness: QsServices.Brightness

    clip: true
    contentWidth: availableWidth
    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

    ColumnLayout {
        width: root.availableWidth
        spacing: 14

        // Power Profiles & Modes
        SettingsCard {
            title: "Performance & Modes"
            subtitle: "System power policy, gaming optimizations & idle control"
            icon: "󰓅"
            iconColor: pywal.warning

            SettingsRow {
                title: "Power Profile"
                subtitle: powerProfiles.isAvailable
                    ? `Active: ${powerProfiles.getProfileLabel(powerProfiles.activeProfile)}`
                    : "power-profiles-daemon not available"
                icon: powerProfiles.getProfileIcon(powerProfiles.activeProfile)
                iconColor: pywal.warning

                SettingsSegmented {
                    enabled: powerProfiles.isAvailable
                    currentValue: powerProfiles.activeProfile
                    activeColor: pywal.warning
                    options: [
                        { value: "power-saver", label: "Saver",       icon: "󰂎" },
                        { value: "balanced",    label: "Balanced",    icon: "󰾅" },
                        { value: "performance", label: "Performance", icon: "󰓅" }
                    ]
                    onSelected: val => powerProfiles.setProfile(val)
                }
            }

            SettingsRow {
                title: "Gaming Mode"
                subtitle: gamingMode.enabled ? "Performance tweaks & animations disabled" : "Standard desktop animations"
                icon: "󰾴"
                iconColor: gamingMode.enabled ? pywal.success : pywal.onSurfaceMuted

                SettingsSwitch {
                    checked: gamingMode.enabled
                    activeColor: pywal.success
                    onToggled: gamingMode.toggle()
                }
            }

            SettingsRow {
                title: "Caffeine (Keep Awake)"
                subtitle: idleInhibitor.inhibited ? "Preventing idle suspend & screen lock" : "Normal idle timeout"
                icon: idleInhibitor.inhibited ? "󰅶" : "󰾪"
                iconColor: idleInhibitor.inhibited ? pywal.info : pywal.onSurfaceMuted

                SettingsSwitch {
                    checked: idleInhibitor.inhibited
                    activeColor: pywal.info
                    onToggled: val => idleInhibitor.inhibited = val
                }
            }
        }

        // Brightness
        SettingsCard {
            title: "Screen Brightness"
            subtitle: "Adjust display backlight level"
            icon: "󰃠"
            iconColor: pywal.warning

            SettingsSlider {
                icon: "󰃠"
                accentColor: pywal.warning
                from: 5
                to: 100
                value: brightness.percentage
                onMoved: val => brightness.setBrightness(val / 100)
            }
        }

        // Session Actions
        SettingsCard {
            title: "Session & Power"
            subtitle: "Lock, sign out, suspend or open power menu"
            icon: "󰐥"
            iconColor: pywal.error

            GridLayout {
                Layout.fillWidth: true
                columns: 4
                columnSpacing: 10
                rowSpacing: 10

                SettingsButton {
                    Layout.fillWidth: true
                    label: "Lock"
                    icon: "󰌾"
                    variant: "tonal"
                    onClicked: Quickshell.execDetached([
                        "dbus-send", "--system", "--type=method_call", "--print-reply",
                        "--dest=org.freedesktop.DisplayManager",
                        "/org/freedesktop/DisplayManager/Seat0",
                        "org.freedesktop.DisplayManager.Seat.SwitchToGreeter"
                    ])
                }

                SettingsButton {
                    Layout.fillWidth: true
                    label: "Suspend"
                    icon: "󰒲"
                    variant: "tonal"
                    onClicked: Quickshell.execDetached(["systemctl", "suspend"])
                }

                SettingsButton {
                    Layout.fillWidth: true
                    label: "Logout"
                    icon: "󰗼"
                    variant: "tonal"
                    onClicked: Quickshell.execDetached(["hyprctl", "dispatch", "exit"])
                }

                SettingsButton {
                    Layout.fillWidth: true
                    label: "Power Menu"
                    icon: "󰐥"
                    variant: "danger"
                    onClicked: Quickshell.execDetached(["wlogout"])
                }
            }
        }
    }
}
