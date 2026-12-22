import QtQuick 6.10
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import "../../components/effects"

PanelWindow {
    id: root

    property bool shouldShow: false
    property int selectedIndex: 0
    property int pendingActionIndex: -1

    visible: shouldShow || card.opacity > 0.01

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.namespace: "quickshell-powermenu"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shouldShow ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    readonly property var actions: [
        {
            id: "lock",
            label: "Lock",
            shortcut: "L",
            icon: "󰌾",
            destructive: false,
            command: ["loginctl", "lock-session"]
        },
        {
            id: "suspend",
            label: "Suspend",
            shortcut: "S",
            icon: "󰤄",
            destructive: false,
            command: ["systemctl", "suspend"]
        },
        {
            id: "logout",
            label: "Logout",
            shortcut: "E",
            icon: "󰍃",
            destructive: true,
            command: ["hyprctl", "dispatch", "exit"]
        },
        {
            id: "reboot",
            label: "Reboot",
            shortcut: "R",
            icon: "󰜉",
            destructive: true,
            command: ["systemctl", "reboot"]
        },
        {
            id: "poweroff",
            label: "Shutdown",
            shortcut: "P",
            icon: "󰐥",
            destructive: true,
            command: ["systemctl", "poweroff"]
        }
    ]

    function openMenu() {
        selectedIndex = 0
        pendingActionIndex = -1
        shouldShow = true
    }

    function closeMenu() {
        pendingActionIndex = -1
        shouldShow = false
    }

    function toggleMenu() {
        if (shouldShow) closeMenu()
        else openMenu()
    }

    function triggerAction(idx) {
        if (idx < 0 || idx >= actions.length) return
        const act = actions[idx]
        if (act.destructive && pendingActionIndex !== idx) {
            selectedIndex = idx
            pendingActionIndex = idx
            return
        }
        closeMenu()
        Quickshell.execDetached(act.command)
    }

    // Backdrop scrim
    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Pywal.background, 0.55)
        opacity: root.shouldShow ? 1.0 : 0.0

        Behavior on opacity {
            NumberAnimation {
                duration: Material3Anim.short4
                easing.type: Easing.OutCubic
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: root.closeMenu()
        }
    }

    // Keyboard handler
    Item {
        id: keyHandler
        anchors.fill: parent
        focus: root.shouldShow

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                if (root.pendingActionIndex !== -1) {
                    root.pendingActionIndex = -1
                } else {
                    root.closeMenu()
                }
                event.accepted = true
            } else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
                root.pendingActionIndex = -1
                root.selectedIndex = (root.selectedIndex - 1 + root.actions.length) % root.actions.length
                event.accepted = true
            } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L && (event.modifiers & Qt.ControlModifier)) {
                root.pendingActionIndex = -1
                root.selectedIndex = (root.selectedIndex + 1) % root.actions.length
                event.accepted = true
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                root.triggerAction(root.selectedIndex)
                event.accepted = true
            } else if (event.text && event.text.length === 1) {
                const keyUpper = event.text.toUpperCase()
                const idx = root.actions.findIndex(a => a.shortcut === keyUpper)
                if (idx !== -1) {
                    root.triggerAction(idx)
                    event.accepted = true
                }
            }
        }
    }

    // Center card
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: contentCol.implicitWidth + 48
        height: contentCol.implicitHeight + 40
        radius: 20
        color: Pywal.surfaceContainerHighest
        border.width: 1
        border.color: Qt.alpha(Pywal.outlineVariant, 0.5)

        opacity: root.shouldShow ? 1.0 : 0.0
        scale: root.shouldShow ? 1.0 : 0.94

        Behavior on opacity {
            NumberAnimation {
                duration: Material3Anim.short4
                easing.type: Easing.OutCubic
            }
        }

        Behavior on scale {
            NumberAnimation {
                duration: Material3Anim.medium1
                easing.type: Easing.OutBack
                easing.overshoot: 1.05
            }
        }

        MouseArea {
            anchors.fill: parent
            // Swallow clicks inside card so backdrop doesn't close
        }

        ColumnLayout {
            id: contentCol
            anchors.centerIn: parent
            spacing: 20

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: root.pendingActionIndex >= 0
                    ? `Press Enter or click again to ${root.actions[root.pendingActionIndex].label}`
                    : "Power & Session"
                font.pixelSize: 15
                font.weight: Font.DemiBold
                color: root.pendingActionIndex >= 0 ? Pywal.error : Pywal.foreground
            }

            RowLayout {
                spacing: 14

                Repeater {
                    model: root.actions

                    Rectangle {
                        id: tile
                        required property var modelData
                        required property int index

                        readonly property bool isSelected: root.selectedIndex === index
                        readonly property bool isPending: root.pendingActionIndex === index
                        readonly property color accentColor: modelData.destructive ? Pywal.error : Pywal.primary

                        Layout.preferredWidth: 96
                        Layout.preferredHeight: 108
                        radius: 16

                        color: {
                            if (isPending) return Qt.alpha(accentColor, 0.28)
                            if (tileMouse.containsMouse || isSelected) return Qt.alpha(accentColor, 0.16)
                            return Qt.alpha(Pywal.surfaceContainerHigh, 0.7)
                        }

                        border.width: (isSelected || isPending) ? 2 : 1
                        border.color: {
                            if (isPending) return accentColor
                            if (isSelected || tileMouse.containsMouse) return Qt.alpha(accentColor, 0.6)
                            return Qt.alpha(Pywal.outlineVariant, 0.35)
                        }

                        scale: tileMouse.pressed ? 0.94 : (isPending ? 1.04 : 1.0)

                        Behavior on color {
                            ColorAnimation { duration: Material3Anim.short3; easing.type: Easing.OutCubic }
                        }
                        Behavior on border.color {
                            ColorAnimation { duration: Material3Anim.short3; easing.type: Easing.OutCubic }
                        }
                        Behavior on scale {
                            NumberAnimation { duration: Material3Anim.short3; easing.type: Easing.OutCubic }
                        }

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: tile.modelData.icon
                                font.family: "Material Design Icons"
                                font.pixelSize: 28
                                color: (tile.isSelected || tile.isPending || tileMouse.containsMouse)
                                    ? tile.accentColor
                                    : Pywal.foreground
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: tile.isPending ? "Confirm?" : tile.modelData.label
                                font.pixelSize: 13
                                font.weight: Font.Medium
                                color: Pywal.foreground
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: `[${tile.modelData.shortcut}]`
                                font.pixelSize: 11
                                color: Qt.alpha(Pywal.foreground, 0.55)
                            }
                        }

                        MouseArea {
                            id: tileMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.selectedIndex = tile.index
                            onClicked: root.triggerAction(tile.index)
                        }
                    }
                }
            }
        }
    }
}
