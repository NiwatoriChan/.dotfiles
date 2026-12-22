import QtQuick 6.10
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import "../../components/effects"

PanelWindow {
    id: root

    property bool shouldShow: false
    property string query: ""
    property int selectedIndex: 0

    visible: shouldShow || card.opacity > 0.01

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.namespace: "quickshell-clipboard"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shouldShow ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    readonly property var filteredItems: {
        const q = query.trim().toLowerCase()
        const src = Clipboard.items || []
        if (!q.length) return src
        return src.filter(item => item.text.toLowerCase().includes(q))
    }

    onFilteredItemsChanged: {
        if (selectedIndex >= filteredItems.length) {
            selectedIndex = Math.max(0, filteredItems.length - 1)
        }
    }

    function openMenu() {
        query = ""
        selectedIndex = 0
        Clipboard.refresh()
        shouldShow = true
        searchInput.forceActiveFocus()
    }

    function closeMenu() {
        shouldShow = false
        query = ""
        Clipboard.items = []
    }

    function toggleMenu() {
        if (shouldShow) closeMenu()
        else openMenu()
    }

    function copySelected() {
        if (selectedIndex >= 0 && selectedIndex < filteredItems.length) {
            Clipboard.copyItem(filteredItems[selectedIndex])
            closeMenu()
        }
    }

    // Backdrop scrim
    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Pywal.background, 0.5)
        opacity: root.shouldShow ? 1.0 : 0.0

        Behavior on opacity {
            NumberAnimation { duration: Material3Anim.short4; easing.type: Easing.OutCubic }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: root.closeMenu()
        }
    }

    // Center panel
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: 560
        height: 480
        radius: 20
        color: Pywal.surfaceContainerHighest
        border.width: 1
        border.color: Qt.alpha(Pywal.outlineVariant, 0.5)

        opacity: root.shouldShow ? 1.0 : 0.0
        scale: root.shouldShow ? 1.0 : 0.95

        Behavior on opacity {
            NumberAnimation { duration: Material3Anim.short4; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation { duration: Material3Anim.medium1; easing.type: Easing.OutCubic }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Text {
                    text: "󰅌"
                    font.family: "Material Design Icons"
                    font.pixelSize: 20
                    color: Pywal.primary
                }

                Text {
                    text: "Clipboard History"
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                    color: Pywal.foreground
                    Layout.fillWidth: true
                }

                Rectangle {
                    visible: Clipboard.available && Clipboard.items.length > 0
                    width: clearLabel.implicitWidth + 16
                    height: 28
                    radius: 8
                    color: clearMouse.containsMouse ? Qt.alpha(Pywal.error, 0.22) : Qt.alpha(Pywal.error, 0.12)

                    Text {
                        id: clearLabel
                        anchors.centerIn: parent
                        text: "Clear"
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        color: Pywal.error
                    }

                    MouseArea {
                        id: clearMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Clipboard.wipeAll()
                    }
                }
            }

            // Search bar
            Rectangle {
                Layout.fillWidth: true
                height: 40
                radius: 12
                color: Qt.alpha(Pywal.surfaceContainerHigh, 0.85)
                border.width: searchInput.activeFocus ? 1.5 : 1
                border.color: searchInput.activeFocus ? Pywal.primary : Qt.alpha(Pywal.outlineVariant, 0.4)

                TextInput {
                    id: searchInput
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    verticalAlignment: TextInput.AlignVCenter
                    color: Pywal.foreground
                    font.pixelSize: 14
                    clip: true
                    text: root.query
                    onTextChanged: {
                        root.query = text
                        root.selectedIndex = 0
                    }

                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        text: Clipboard.available ? "Search clipboard..." : "cliphist not installed"
                        color: Qt.alpha(Pywal.foreground, 0.45)
                        font.pixelSize: 14
                        visible: !searchInput.text.length
                    }

                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Escape) {
                            root.closeMenu()
                            event.accepted = true
                        } else if (event.key === Qt.Key_Down) {
                            if (root.filteredItems.length > 0) {
                                root.selectedIndex = (root.selectedIndex + 1) % root.filteredItems.length
                                clipList.positionViewAtIndex(root.selectedIndex, ListView.Contain)
                            }
                            event.accepted = true
                        } else if (event.key === Qt.Key_Up) {
                            if (root.filteredItems.length > 0) {
                                root.selectedIndex = (root.selectedIndex - 1 + root.filteredItems.length) % root.filteredItems.length
                                clipList.positionViewAtIndex(root.selectedIndex, ListView.Contain)
                            }
                            event.accepted = true
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            root.copySelected()
                            event.accepted = true
                        }
                    }
                }
            }

            // Empty / unavailable state
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: !Clipboard.available || root.filteredItems.length === 0

                Text {
                    anchors.centerIn: parent
                    horizontalAlignment: Text.AlignHCenter
                    width: parent.width - 32
                    wrapMode: Text.Wrap
                    color: Qt.alpha(Pywal.foreground, 0.6)
                    font.pixelSize: 13
                    text: !Clipboard.available
                        ? "cliphist is not installed.\nAdd cliphist to your Nix packages and run:\nwl-paste --watch cliphist store"
                        : (root.query.length ? "No matching entries." : "Clipboard history is empty.")
                }
            }

            // List
            ListView {
                id: clipList
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: Clipboard.available && root.filteredItems.length > 0
                clip: true
                spacing: 6
                model: root.filteredItems

                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index

                    width: clipList.width
                    height: 44
                    radius: 10
                    readonly property bool isSelected: root.selectedIndex === index
                    color: isSelected
                        ? Qt.alpha(Pywal.primary, 0.18)
                        : (rowMouse.containsMouse ? Qt.alpha(Pywal.surfaceContainerHigh, 0.9) : Qt.alpha(Pywal.surfaceContainerHigh, 0.5))
                    border.width: isSelected ? 1 : 0
                    border.color: Qt.alpha(Pywal.primary, 0.5)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 8
                        spacing: 8

                        Text {
                            text: row.modelData.isBinary ? "󰋩" : "󰈚"
                            font.family: "Material Design Icons"
                            font.pixelSize: 16
                            color: row.isSelected ? Pywal.primary : Qt.alpha(Pywal.foreground, 0.6)
                        }

                        Text {
                            Layout.fillWidth: true
                            text: row.modelData.text
                            color: Pywal.foreground
                            font.pixelSize: 13
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }

                        Rectangle {
                            width: 26
                            height: 26
                            radius: 6
                            color: delMouse.containsMouse ? Qt.alpha(Pywal.error, 0.22) : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "󰆴"
                                font.family: "Material Design Icons"
                                font.pixelSize: 14
                                color: delMouse.containsMouse ? Pywal.error : Qt.alpha(Pywal.foreground, 0.45)
                            }

                            MouseArea {
                                id: delMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Clipboard.deleteItem(row.modelData)
                            }
                        }
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        anchors.rightMargin: 36
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.selectedIndex = row.index
                        onClicked: {
                            Clipboard.copyItem(row.modelData)
                            root.closeMenu()
                        }
                    }
                }
            }
        }
    }
}
