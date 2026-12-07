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
    readonly property var audio: QsServices.Audio
    readonly property string fontFamily: QsConfig.Config.appearance.fontFamily ?? "Inter"

    clip: true
    contentWidth: availableWidth
    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

    Component.onCompleted: audio.refreshStatus()

    ColumnLayout {
        width: root.availableWidth
        spacing: 14

        // Master Output & Input
        SettingsCard {
            title: "Volume Levels"
            subtitle: "Default PipeWire output and microphone"
            icon: "󰕾"
            iconColor: pywal.success

            SettingsSlider {
                icon: audio.muted ? "󰖁" : "󰕾"
                accentColor: audio.muted ? pywal.error : pywal.success
                from: 0
                to: 150
                value: audio.percentage
                onIconClicked: audio.toggleMute()
                onMoved: val => audio.setVolume(val / 100)
            }

            SettingsSlider {
                icon: audio.sourceMuted ? "󰍭" : "󰍬"
                accentColor: audio.sourceMuted ? pywal.error : pywal.info
                from: 0
                to: 150
                value: audio.sourcePercentage
                onIconClicked: audio.toggleSourceMute()
                onMoved: val => audio.setSourceVolume(val / 100)
            }
        }

        // Output Devices
        SettingsCard {
            title: "Output Devices"
            subtitle: `${audio.sinks.length} sink(s) detected`
            icon: "󰓃"
            iconColor: pywal.primary

            Repeater {
                model: audio.sinks

                delegate: SettingsRow {
                    required property var modelData
                    title: modelData.name ?? "Audio Sink"
                    subtitle: modelData.isDefault ? "Default output device" : "Click to set as default"
                    icon: modelData.isDefault ? "󰄬" : "󰓃"
                    iconColor: modelData.isDefault ? pywal.success : pywal.onSurfaceMuted
                    clickable: !modelData.isDefault
                    onClicked: audio.setDefaultSink(modelData.id)

                    SettingsButton {
                        visible: !modelData.isDefault
                        label: "Use"
                        variant: "tonal"
                        onClicked: audio.setDefaultSink(modelData.id)
                    }
                }
            }

            Text {
                visible: audio.sinks.length === 0
                text: "No audio output devices found."
                font.family: root.fontFamily
                font.pixelSize: 12
                color: pywal.onSurfaceMuted
            }
        }

        // Active Streams
        SettingsCard {
            title: "Application Streams"
            subtitle: audio.streams.length > 0 ? `${audio.streams.length} active playback stream(s)` : "No active audio playback"
            icon: "󰎈"
            iconColor: pywal.secondary

            Repeater {
                model: audio.streams

                delegate: ColumnLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: modelData.name ?? `Stream #${modelData.id}`
                        font.family: root.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        color: pywal.foreground
                    }

                    SettingsSlider {
                        icon: modelData.muted ? "󰖁" : "󰕾"
                        accentColor: modelData.muted ? pywal.error : pywal.secondary
                        from: 0
                        to: 150
                        value: Math.round((modelData.volume ?? 1.0) * 100)
                        onIconClicked: audio.setNodeMute(modelData.id, !modelData.muted)
                        onMoved: val => audio.setNodeVolume(modelData.id, val / 100)
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                SettingsButton {
                    label: "Open Pavucontrol"
                    icon: "󰺢"
                    onClicked: Quickshell.execDetached(["pavucontrol"])
                }
            }
        }
    }
}
