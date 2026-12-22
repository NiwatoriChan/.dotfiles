import QtQuick 6.10
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services
import "../../components/effects"

PanelWindow {
    id: root

    property bool shouldShow: false
    property bool showPreview: false
    property real cursorX: root.width / 2
    property real cursorY: root.height / 2

    visible: shouldShow || bar.opacity > 0.01

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.namespace: "quickshell-capture"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shouldShow ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    function openMenu() {
        showPreview = Screenshot.lastScreenshotPath.length > 0
        cursorPosProc.running = true
        shouldShow = true
    }

    Process {
        id: cursorPosProc
        command: ["hyprctl", "cursorpos", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const pos = JSON.parse(text)
                    const sx = root.screen ? root.screen.x : 0
                    const sy = root.screen ? root.screen.y : 0
                    root.cursorX = pos.x - sx
                    root.cursorY = pos.y - sy
                } catch (e) {
                    root.cursorX = root.width / 2
                    root.cursorY = root.height / 2
                }
            }
        }
    }

    function closeMenu() {
        shouldShow = false
    }

    function toggleMenu() {
        if (shouldShow) closeMenu()
        else openMenu()
    }

    function capture(mode) {
        closeMenu()
        if (mode === "region") {
            Quickshell.execDetached(["sh", "-c", "sleep 0.2 && geom=$(slurp) && [ -n \"$geom\" ] && grim -g \"$geom\" - | wl-copy"])
        } else {
            Screenshot.takeScreenshot(mode)
        }
    }

    // Backdrop click-to-close
    MouseArea {
        anchors.fill: parent
        enabled: root.shouldShow
        onClicked: root.closeMenu()
    }

    // Escape to close
    Item {
        anchors.fill: parent
        focus: root.shouldShow
        Keys.onEscapePressed: root.closeMenu()
    }

    // Floating capture toolbar centered at cursor (clamped to screen bounds)
    Rectangle {
        id: bar
        x: Math.max(16, Math.min(root.width - width - 16, root.cursorX - width / 2))
        y: Math.max(16, Math.min(root.height - height - 16, root.cursorY - height / 2))
        width: toolbarRow.implicitWidth + 28
        height: 60
        radius: 18
        color: Qt.alpha(Pywal.surfaceContainerHighest, 0.78)
        border.width: 1
        border.color: Qt.alpha(Pywal.outlineVariant, 0.5)

        opacity: root.shouldShow ? 1.0 : 0.0
        scale: root.shouldShow ? 1.0 : 0.94

        Behavior on opacity {
            NumberAnimation { duration: Material3Anim.short4; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation { duration: Material3Anim.medium1; easing.type: Easing.OutBack; easing.overshoot: 1.05 }
        }

        MouseArea { anchors.fill: parent }

        RowLayout {
            id: toolbarRow
            anchors.centerIn: parent
            spacing: 8

            Repeater {
                model: [
                    { id: "region", label: "Region", icon: "󰩭", action: () => root.capture("region") },
                    { id: "window", label: "Window", icon: "󰖯", action: () => root.capture("window") },
                    { id: "screen", label: "Full", icon: "󰍹", action: () => root.capture("screen") }
                ]

                Rectangle {
                    id: btn
                    required property var modelData
                    readonly property bool isDanger: modelData.isDanger ?? false
                    readonly property color accent: isDanger ? Pywal.error : Pywal.primary

                    Layout.preferredHeight: 44
                    Layout.preferredWidth: btnRow.implicitWidth + 22
                    radius: 12
                    color: btnMouse.containsMouse
                        ? Qt.alpha(accent, 0.2)
                        : Qt.alpha(Pywal.surfaceContainerHigh, 0.7)
                    border.width: btnMouse.containsMouse ? 1 : 0
                    border.color: Qt.alpha(accent, 0.5)

                    RowLayout {
                        id: btnRow
                        anchors.centerIn: parent
                        spacing: 7

                        Text {
                            text: btn.modelData.icon
                            font.family: "Material Design Icons"
                            font.pixelSize: 18
                            color: btn.isDanger ? Pywal.error : (btnMouse.containsMouse ? Pywal.primary : Pywal.foreground)
                        }

                        Text {
                            text: btn.modelData.label
                            font.pixelSize: 13
                            font.weight: Font.Medium
                            color: Pywal.foreground
                        }
                    }

                    MouseArea {
                        id: btnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: btn.modelData.action()
                    }
                }
            }

            // Close button
            Rectangle {
                Layout.preferredWidth: 36
                Layout.preferredHeight: 44
                radius: 12
                color: closeMouse.containsMouse ? Qt.alpha(Pywal.error, 0.16) : "transparent"

                Text {
                    anchors.centerIn: parent
                    text: "󰅖"
                    font.family: "Material Design Icons"
                    font.pixelSize: 16
                    color: closeMouse.containsMouse ? Pywal.error : Qt.alpha(Pywal.foreground, 0.6)
                }

                MouseArea {
                    id: closeMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.closeMenu()
                }
            }
        }
    }

    // Last capture preview card
    Rectangle {
        visible: root.shouldShow && root.showPreview && Screenshot.lastScreenshotPath.length > 0
        anchors.horizontalCenter: bar.horizontalCenter
        anchors.bottom: bar.top
        anchors.bottomMargin: 12
        width: 240
        height: 148
        radius: 14
        color: Qt.alpha(Pywal.surfaceContainerHighest, 0.78)
        border.width: 1
        border.color: Qt.alpha(Pywal.outlineVariant, 0.5)
        clip: true

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 6

            Image {
                Layout.fillWidth: true
                Layout.fillHeight: true
                source: Screenshot.lastScreenshotPath.length > 0 ? "file://" + Screenshot.lastScreenshotPath : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    Layout.fillWidth: true
                    text: "Last capture"
                    font.pixelSize: 11
                    color: Qt.alpha(Pywal.foreground, 0.7)
                    elide: Text.ElideRight
                }

                Rectangle {
                    width: openLbl.implicitWidth + 12
                    height: 22
                    radius: 6
                    color: openMouse.containsMouse ? Qt.alpha(Pywal.primary, 0.25) : Qt.alpha(Pywal.primary, 0.15)

                    Text {
                        id: openLbl
                        anchors.centerIn: parent
                        text: "Open"
                        font.pixelSize: 11
                        color: Pywal.primary
                    }

                    MouseArea {
                        id: openMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Quickshell.execDetached(["xdg-open", Screenshot.lastScreenshotPath])
                            root.closeMenu()
                        }
                    }
                }
            }
        }
    }
}
