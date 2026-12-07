import QtQuick 6.10
import QtQuick.Layouts 6.10
import QtQuick.Controls 6.10
import Quickshell
import Quickshell.Bluetooth as QsBt
import "../../../services" as QsServices
import "../../../config" as QsConfig
import "../components"

ScrollView {
    id: root

    readonly property var pywal: QsServices.Pywal
    readonly property var bt: QsServices.Bluetooth
    readonly property string fontFamily: QsConfig.Config.appearance.fontFamily ?? "Inter"
    readonly property var allDevices: QsBt.Bluetooth.devices.values ?? []

    clip: true
    contentWidth: availableWidth
    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

    ColumnLayout {
        width: root.availableWidth
        spacing: 14

        SettingsCard {
            title: "Bluetooth Adapter"
            subtitle: bt.adapter ? (bt.powered ? (bt.connected ? `Connected: ${bt.deviceName}` : "Powered on") : "Powered off") : "No Bluetooth adapter detected"
            icon: bt.powered ? "󰂯" : "󰂲"
            iconColor: bt.powered ? pywal.info : pywal.onSurfaceMuted

            SettingsRow {
                title: "Bluetooth Power"
                subtitle: bt.powered ? "Adapter is enabled" : "Adapter is disabled"
                icon: "󰂯"
                iconColor: bt.powered ? pywal.info : pywal.onSurfaceMuted

                SettingsSwitch {
                    enabled: bt.adapter !== null
                    checked: bt.powered
                    activeColor: pywal.info
                    onToggled: bt.togglePower()
                }
            }

            SettingsRow {
                visible: bt.powered
                title: "Discover Nearby Devices"
                subtitle: (bt.adapter?.discovering ?? false) ? "Scanning for Bluetooth devices..." : "Start scanning"
                icon: "󰂰"
                iconColor: pywal.primary

                SettingsSwitch {
                    checked: bt.adapter?.discovering ?? false
                    onToggled: val => bt.setDiscovering(val)
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                SettingsButton {
                    label: "Open Blueman Manager"
                    icon: "󰂯"
                    onClicked: Quickshell.execDetached(["blueman-manager"])
                }
            }
        }

        SettingsCard {
            visible: bt.powered
            title: "Devices"
            subtitle: `${root.allDevices.length} known device(s)`
            icon: "󰋋"
            iconColor: pywal.secondary

            Repeater {
                model: root.allDevices

                delegate: SettingsRow {
                    required property var modelData
                    title: modelData.name || modelData.alias || modelData.address || "Bluetooth Device"
                    subtitle: `${modelData.connected ? "Connected" : modelData.paired ? "Paired" : "Available"} • ${modelData.address ?? ""}`
                    icon: modelData.connected ? "󰂱" : "󰂯"
                    iconColor: modelData.connected ? pywal.success : pywal.onSurfaceMuted

                    SettingsButton {
                        label: modelData.connected ? "Disconnect" : "Connect"
                        variant: modelData.connected ? "danger" : "primary"
                        onClicked: {
                            if (modelData.connected) {
                                modelData.disconnect()
                            } else {
                                modelData.connect()
                            }
                        }
                    }
                }
            }

            Text {
                visible: root.allDevices.length === 0
                text: "No Bluetooth devices found. Enable discovery to scan."
                font.family: root.fontFamily
                font.pixelSize: 12
                color: pywal.onSurfaceMuted
            }
        }
    }
}
