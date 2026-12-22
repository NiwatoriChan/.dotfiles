import QtQuick 6.10
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Polkit
import qs.services
import "../../components/effects"

Scope {
    id: root

    PolkitAgent {
        id: agent

        onAuthenticationRequestStarted: {
            if (dialog.shouldShow) {
                passwordInput.text = ""
                passwordInput.forceActiveFocus()
            }
        }
    }

    readonly property var activeFlow: agent.flow
    readonly property bool isActive: agent.isActive && activeFlow !== null

    PanelWindow {
        id: dialog

        readonly property bool shouldShow: root.isActive
        visible: shouldShow || card.opacity > 0.01

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        color: "transparent"
        exclusionMode: ExclusionMode.Ignore

        WlrLayershell.namespace: "quickshell-polkit"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: shouldShow ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        onShouldShowChanged: {
            if (shouldShow) {
                passwordInput.text = ""
                Qt.callLater(() => passwordInput.forceActiveFocus())
            }
        }

        function submitPassword() {
            if (!root.activeFlow || !passwordInput.text.length) return
            root.activeFlow.submit(passwordInput.text)
            passwordInput.text = ""
        }

        function cancel() {
            if (root.activeFlow) {
                root.activeFlow.cancelAuthenticationRequest()
            }
            passwordInput.text = ""
        }

        // Backdrop scrim
        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(Pywal.background, 0.55)
            opacity: dialog.shouldShow ? 1.0 : 0.0

            Behavior on opacity {
                NumberAnimation { duration: Material3Anim.short4; easing.type: Easing.OutCubic }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: dialog.cancel()
            }
        }

        // Center card
        Rectangle {
            id: card
            anchors.centerIn: parent
            width: 460
            height: contentCol.implicitHeight + 40
            radius: 20
            color: Pywal.surfaceContainerHighest
            border.width: 1
            border.color: (root.activeFlow?.failed || root.activeFlow?.supplementaryIsError)
                ? Qt.alpha(Pywal.error, 0.7)
                : Qt.alpha(Pywal.outlineVariant, 0.5)

            opacity: dialog.shouldShow ? 1.0 : 0.0
            scale: dialog.shouldShow ? 1.0 : 0.94

            Behavior on opacity {
                NumberAnimation { duration: Material3Anim.short4; easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                NumberAnimation { duration: Material3Anim.medium1; easing.type: Easing.OutBack; easing.overshoot: 1.05 }
            }

            MouseArea {
                anchors.fill: parent
            }

            ColumnLayout {
                id: contentCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 24
                spacing: 14

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Rectangle {
                        width: 40
                        height: 40
                        radius: 12
                        color: Qt.alpha(Pywal.primary, 0.16)

                        Text {
                            anchors.centerIn: parent
                            text: "󰌾"
                            font.family: "Material Design Icons"
                            font.pixelSize: 20
                            color: Pywal.primary
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: "Authentication Required"
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                            color: Pywal.foreground
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.activeFlow?.message ?? ""
                            font.pixelSize: 12
                            color: Qt.alpha(Pywal.foreground, 0.7)
                            wrapMode: Text.Wrap
                            maximumLineCount: 3
                            elide: Text.ElideMiddle
                        }
                    }
                }

                // Password field
                Rectangle {
                    Layout.fillWidth: true
                    height: 42
                    radius: 12
                    visible: root.activeFlow?.isResponseRequired ?? true
                    color: Qt.alpha(Pywal.surfaceContainerHigh, 0.9)
                    border.width: passwordInput.activeFocus ? 1.5 : 1
                    border.color: passwordInput.activeFocus ? Pywal.primary : Qt.alpha(Pywal.outlineVariant, 0.45)

                    TextInput {
                        id: passwordInput
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        verticalAlignment: TextInput.AlignVCenter
                        color: Pywal.foreground
                        font.pixelSize: 14
                        echoMode: (root.activeFlow?.responseVisible ?? false) ? TextInput.Normal : TextInput.Password
                        clip: true

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: root.activeFlow?.inputPrompt || "Password..."
                            color: Qt.alpha(Pywal.foreground, 0.45)
                            font.pixelSize: 13
                            visible: !passwordInput.text.length
                        }

                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                dialog.submitPassword()
                                event.accepted = true
                            } else if (event.key === Qt.Key_Escape) {
                                dialog.cancel()
                                event.accepted = true
                            }
                        }
                    }
                }

                // Error / info message
                Text {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: root.activeFlow?.supplementaryMessage || (root.activeFlow?.failed ? "Authentication failed. Please try again." : "")
                    font.pixelSize: 12
                    color: (root.activeFlow?.supplementaryIsError || root.activeFlow?.failed)
                        ? Pywal.error
                        : Qt.alpha(Pywal.foreground, 0.7)
                    wrapMode: Text.Wrap
                }

                // Action buttons
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        width: cancelLabel.implicitWidth + 28
                        height: 36
                        radius: 10
                        color: cancelMouse.containsMouse
                            ? Qt.alpha(Pywal.surfaceContainerHigh, 1.0)
                            : Qt.alpha(Pywal.surfaceContainerHigh, 0.7)
                        border.width: 1
                        border.color: Qt.alpha(Pywal.outlineVariant, 0.4)

                        Text {
                            id: cancelLabel
                            anchors.centerIn: parent
                            text: "Cancel"
                            font.pixelSize: 13
                            font.weight: Font.Medium
                            color: Pywal.foreground
                        }

                        MouseArea {
                            id: cancelMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: dialog.cancel()
                        }
                    }

                    Rectangle {
                        width: authLabel.implicitWidth + 28
                        height: 36
                        radius: 10
                        opacity: passwordInput.text.length > 0 ? 1.0 : 0.6
                        color: authMouse.containsMouse
                            ? Qt.alpha(Pywal.primary, 0.9)
                            : Pywal.primary

                        Text {
                            id: authLabel
                            anchors.centerIn: parent
                            text: "Authenticate"
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            color: Pywal.background
                        }

                        MouseArea {
                            id: authMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: dialog.submitPassword()
                        }
                    }
                }
            }
        }
    }
}
