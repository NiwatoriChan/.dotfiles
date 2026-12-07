import QtQuick 6.10
import QtQuick.Layouts 6.10
import QtQuick.Controls 6.10
import "../../../services" as QsServices
import "../../../config" as QsConfig
import "../components"

ScrollView {
    id: root

    readonly property var pywal: QsServices.Pywal
    readonly property var monitorsSvc: QsServices.HyprMonitors
    readonly property string fontFamily: QsConfig.Config.appearance.fontFamily ?? "Inter"

    clip: true
    contentWidth: availableWidth
    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

    Component.onCompleted: monitorsSvc.refresh()

    function parseMode(modeStr) {
        const m = String(modeStr || "").match(/^(\d+)x(\d+)@([0-9.]+)/)
        if (!m) return null
        return { width: parseInt(m[1]), height: parseInt(m[2]), refreshRate: parseFloat(m[3]) }
    }

    ColumnLayout {
        width: root.availableWidth
        spacing: 14

        // 15-second rollback confirmation banner (inspired by dwm-titus display preview safety)
        Rectangle {
            visible: monitorsSvc.pendingRevert
            Layout.fillWidth: true
            implicitHeight: revertRow.implicitHeight + 24
            radius: 16
            color: Qt.rgba(pywal.warning.r, pywal.warning.g, pywal.warning.b, 0.18)
            border.width: 1
            border.color: Qt.rgba(pywal.warning.r, pywal.warning.g, pywal.warning.b, 0.45)

            RowLayout {
                id: revertRow
                anchors.fill: parent
                anchors.margins: 12
                spacing: 12

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        text: "Keep display changes?"
                        font.family: root.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        color: pywal.foreground
                    }

                    Text {
                        text: `Reverting automatically in ${monitorsSvc.revertSecondsLeft}s if not confirmed.`
                        font.family: root.fontFamily
                        font.pixelSize: 11
                        color: pywal.onSurfaceMuted
                    }
                }

                SettingsButton {
                    label: "Revert Now"
                    icon: "󰕌"
                    variant: "danger"
                    onClicked: monitorsSvc.revertChanges()
                }

                SettingsButton {
                    label: "Keep Changes"
                    icon: "󰄬"
                    variant: "primary"
                    onClicked: monitorsSvc.confirmChanges()
                }
            }
        }

        // Error banner
        Rectangle {
            visible: monitorsSvc.errorMessage.length > 0
            Layout.fillWidth: true
            implicitHeight: 48
            radius: 14
            color: Qt.rgba(pywal.error.r, pywal.error.g, pywal.error.b, 0.16)
            border.width: 1
            border.color: Qt.rgba(pywal.error.r, pywal.error.g, pywal.error.b, 0.35)

            Text {
                anchors.centerIn: parent
                text: monitorsSvc.errorMessage
                font.family: root.fontFamily
                font.pixelSize: 12
                color: pywal.error
            }
        }

        Repeater {
            model: monitorsSvc.monitors

            delegate: SettingsCard {
                id: monCard
                required property var modelData

                property int draftWidth: modelData.width ?? 1920
                property int draftHeight: modelData.height ?? 1080
                property real draftRefresh: modelData.refreshRate ?? 60
                property real draftScale: modelData.scale ?? 1.0
                property int draftTransform: modelData.transform ?? 0

                title: `${modelData.name} — ${modelData.make ?? ""} ${modelData.model ?? ""}`.trim()
                subtitle: `${modelData.width}×${modelData.height} @ ${Number(modelData.refreshRate ?? 60).toFixed(1)}Hz • Scale ${modelData.scale} • Pos (${modelData.x}, ${modelData.y})`
                icon: "󰍹"
                iconColor: modelData.focused ? pywal.primary : pywal.info

                // Scale presets
                SettingsRow {
                    title: "Display Scale"
                    subtitle: "Live HiDPI scaling factor"
                    icon: "󰍉"
                    iconColor: pywal.info

                    SettingsSegmented {
                        currentValue: Number(monCard.draftScale.toFixed(2))
                        options: [
                            { value: 1.0,  label: "1.0×" },
                            { value: 1.25, label: "1.25×" },
                            { value: 1.5,  label: "1.5×" },
                            { value: 1.75, label: "1.75×" },
                            { value: 2.0,  label: "2.0×" }
                        ]
                        onSelected: val => monCard.draftScale = val
                    }
                }

                // Transform / Rotation
                SettingsRow {
                    title: "Orientation"
                    subtitle: "Display rotation transform"
                    icon: "󰑥"
                    iconColor: pywal.secondary

                    SettingsSegmented {
                        currentValue: monCard.draftTransform
                        options: [
                            { value: 0, label: "0°" },
                            { value: 1, label: "90°" },
                            { value: 2, label: "180°" },
                            { value: 3, label: "270°" }
                        ]
                        onSelected: val => monCard.draftTransform = val
                    }
                }

                // Available modes (top unique modes)
                SettingsRow {
                    visible: Array.isArray(monCard.modelData.availableModes) && monCard.modelData.availableModes.length > 0
                    title: "Resolution & Refresh Rate"
                    subtitle: `Selected: ${monCard.draftWidth}×${monCard.draftHeight} @ ${Number(monCard.draftRefresh).toFixed(2)}Hz`
                    icon: "󰹑"

                    ComboBox {
                        id: modeCombo
                        implicitWidth: 210
                        model: (monCard.modelData.availableModes ?? []).slice(0, 20)
                        currentIndex: {
                            const list = model ?? []
                            for (let i = 0; i < list.length; i++) {
                                const p = root.parseMode(list[i])
                                if (p && p.width === monCard.draftWidth && p.height === monCard.draftHeight
                                    && Math.abs(p.refreshRate - monCard.draftRefresh) < 1.0) {
                                    return i
                                }
                            }
                            return 0
                        }
                        onActivated: idx => {
                            const p = root.parseMode(model[idx])
                            if (p) {
                                monCard.draftWidth = p.width
                                monCard.draftHeight = p.height
                                monCard.draftRefresh = p.refreshRate
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: "Changes apply live via hyprctl with a 15s automatic revert safety net."
                        font.family: root.fontFamily
                        font.pixelSize: 11
                        color: pywal.onSurfaceMuted
                    }

                    SettingsButton {
                        label: "Apply Monitor"
                        icon: "󰄬"
                        variant: "primary"
                        onClicked: {
                            monitorsSvc.applyMonitor(
                                monCard.modelData.name,
                                monCard.draftWidth,
                                monCard.draftHeight,
                                monCard.draftRefresh,
                                monCard.modelData.x ?? 0,
                                monCard.modelData.y ?? 0,
                                monCard.draftScale,
                                monCard.draftTransform
                            )
                        }
                    }
                }
            }
        }
    }
}
