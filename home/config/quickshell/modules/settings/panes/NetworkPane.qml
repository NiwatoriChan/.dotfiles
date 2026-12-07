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
    readonly property var network: QsServices.Network
    readonly property string fontFamily: QsConfig.Config.appearance.fontFamily ?? "Inter"

    property string pendingSsid: ""

    clip: true
    contentWidth: availableWidth
    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

    Component.onCompleted: {
        network.refreshDevices()
        network.refreshSavedNetworks()
    }

    ColumnLayout {
        width: root.availableWidth
        spacing: 14

        // Radio & Status
        SettingsCard {
            title: "Connectivity"
            subtitle: network.connected ? `Connected to ${network.ssid}` : "Disconnected"
            icon: network.connected ? "󰖩" : "󰖪"
            iconColor: network.connected ? pywal.success : pywal.warning

            SettingsRow {
                title: "Wi-Fi Radio"
                subtitle: network.wifiEnabled ? "Enabled" : "Disabled"
                icon: "󰖩"
                iconColor: network.wifiEnabled ? pywal.primary : pywal.onSurfaceMuted

                SettingsSwitch {
                    checked: network.wifiEnabled
                    onToggled: val => network.enableWifi(val)
                }
            }

            SettingsRow {
                visible: network.ethernetSharingAvailable || network.ethernetSharingActive
                title: "RJ45 Ethernet Sharing"
                subtitle: network.ethernetSharingActive ? "Sharing internet over Ethernet" : "Share Wi-Fi connection via RJ45"
                icon: "󰈀"
                iconColor: network.ethernetSharingActive ? pywal.success : pywal.primary

                SettingsSwitch {
                    checked: network.ethernetSharingActive
                    activeColor: pywal.success
                    onToggled: network.toggleEthernetSharing()
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                SettingsButton {
                    label: network.scanning ? "Scanning..." : "Rescan Wi-Fi"
                    icon: "󰑐"
                    enabled: network.wifiEnabled && !network.scanning
                    onClicked: network.rescanWifi()
                }

                SettingsButton {
                    visible: network.wifiConnected
                    label: "Disconnect"
                    icon: "󰖪"
                    variant: "danger"
                    onClicked: network.disconnectFromNetwork()
                }

                Item { Layout.fillWidth: true }

                SettingsButton {
                    label: "Advanced (nm-connection-editor)"
                    icon: "󰒓"
                    onClicked: Quickshell.execDetached(["nm-connection-editor"])
                }
            }
        }

        // Inline password prompt for new Wi-Fi networks
        SettingsCard {
            visible: root.pendingSsid.length > 0
            title: `Connect to ${root.pendingSsid}`
            subtitle: "Enter Wi-Fi passphrase"
            icon: "󰌾"
            iconColor: pywal.warning

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                TextField {
                    id: passField
                    Layout.fillWidth: true
                    placeholderText: "Wi-Fi password"
                    echoMode: TextInput.Password
                    color: pywal.foreground
                    font.family: root.fontFamily
                    font.pixelSize: 13
                    onAccepted: {
                        network.connectToNetwork(root.pendingSsid, passField.text)
                        passField.text = ""
                        root.pendingSsid = ""
                    }
                }

                SettingsButton {
                    label: "Cancel"
                    variant: "ghost"
                    onClicked: {
                        passField.text = ""
                        root.pendingSsid = ""
                    }
                }

                SettingsButton {
                    label: "Connect"
                    variant: "primary"
                    onClicked: {
                        network.connectToNetwork(root.pendingSsid, passField.text)
                        passField.text = ""
                        root.pendingSsid = ""
                    }
                }
            }
        }

        // Available Wi-Fi Networks
        SettingsCard {
            visible: network.wifiEnabled
            title: "Available Networks"
            subtitle: `${network.networks.length} access point(s) nearby`
            icon: "󰤨"

            Repeater {
                model: network.networks

                delegate: SettingsRow {
                    required property var modelData
                    readonly property bool isSaved: network.isNetworkSaved(modelData.ssid)

                    title: modelData.ssid || "(Hidden Network)"
                    subtitle: `${modelData.active ? "Connected" : isSaved ? "Saved" : "Secured"} • Signal ${modelData.strength}%`
                    icon: modelData.active ? "󰄬" : "󰖩"
                    iconColor: modelData.active ? pywal.success : pywal.primary

                    SettingsButton {
                        visible: !modelData.active
                        label: isSaved ? "Connect" : "Join"
                        variant: isSaved ? "primary" : "tonal"
                        onClicked: {
                            if (isSaved) {
                                network.connectToNetwork(modelData.ssid, "")
                            } else {
                                root.pendingSsid = modelData.ssid
                                Qt.callLater(() => passField.forceActiveFocus())
                            }
                        }
                    }
                }
            }
        }
    }
}
