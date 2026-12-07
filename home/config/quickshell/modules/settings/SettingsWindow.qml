import QtQuick 6.10
import QtQuick.Layouts 6.10
import QtQuick.Controls 6.10
import Quickshell
import Quickshell.Wayland
import "../../config" as QsConfig
import "../../services" as QsServices
import "../../components/effects"
import "components"

PanelWindow {
    id: root

    property bool shouldShow: false
    property string selectedSectionId: "appearance"
    property string searchQuery: ""

    readonly property var config: QsConfig.Config
    readonly property var pywal: QsServices.Pywal
    readonly property string fontFamily: config.appearance.fontFamily ?? "Inter"
    readonly property string iconFont: config.appearance.materialIconFont ?? "Material Design Icons"

    component DeferredPane: Item {
        id: paneHost
        property bool selected: false
        property bool windowVisible: false
        property url source: ""

        visible: selected

        Loader {
            id: paneLoader
            anchors.fill: parent
            asynchronous: true
            active: paneHost.selected && paneHost.windowVisible
            source: paneHost.source

            onStatusChanged: {
                if (status === Loader.Error) {
                    QsServices.Logger.error("DeferredPane", `Failed to load ${paneHost.source}`)
                }
            }
        }

        Text {
            anchors.centerIn: parent
            visible: paneHost.selected && paneLoader.status === Loader.Loading
            text: "Loading..."
            font.family: root.fontFamily
            font.pixelSize: 13
            color: root.pywal.onSurfaceMuted
        }
    }

    readonly property var sections: [
        { id: "appearance", label: "Appearance", description: "Pywal palette, wallpaper & fonts", icon: "󰏘", accent: pywal.primary, source: "panes/AppearancePane.qml" },
        { id: "displays",   label: "Displays",   description: "Monitors, modes, scale & layout", icon: "󰍹", accent: pywal.info, source: "panes/DisplaysPane.qml" },
        { id: "audio",      label: "Audio",      description: "Outputs, mic & active streams", icon: "󰕾", accent: pywal.success, source: "panes/AudioPane.qml" },
        { id: "network",    label: "Network",    description: "Wi-Fi, Ethernet & sharing", icon: "󰖩", accent: pywal.primary, source: "panes/NetworkPane.qml" },
        { id: "bluetooth",  label: "Bluetooth",  description: "Adapter, scan & devices", icon: "󰂯", accent: pywal.info, source: "panes/BluetoothPane.qml" },
        { id: "power",      label: "Power",      description: "Profiles, Gaming, Caffeine & session", icon: "󰚥", accent: pywal.warning, source: "panes/PowerPane.qml" },
        { id: "shell",      label: "Shell & UI", description: "Live shell.json tweaks", icon: "󰒓", accent: pywal.secondary, source: "panes/ShellPane.qml" },
        { id: "nixos",      label: "NixOS",      description: "Dotfiles ./nu shortcuts & store", icon: "󱄅", accent: pywal.primary, source: "panes/NixosPane.qml" },
        { id: "system",     label: "System",     description: "Hardware stats & Quickshell tools", icon: "󰍛", accent: pywal.tertiary, source: "panes/SystemPane.qml" }
    ]

    readonly property var filteredSections: {
        const q = root.searchQuery.trim().toLowerCase()
        if (q.length === 0) return root.sections
        return root.sections.filter(s =>
            s.label.toLowerCase().includes(q)
            || s.description.toLowerCase().includes(q)
            || s.id.toLowerCase().includes(q)
        )
    }

    readonly property var currentSection: {
        for (let i = 0; i < root.sections.length; i++) {
            if (root.sections[i].id === root.selectedSectionId) return root.sections[i]
        }
        return root.sections[0]
    }

    function toggleSettings(): void {
        if (root.shouldShow) closeSettings()
        else openSettings()
    }

    function openSettings(): void {
        root.shouldShow = true
        Qt.callLater(() => searchInput.forceActiveFocus())
    }

    function openSection(sectionId: string): void {
        const found = root.sections.find(s => s.id === sectionId)
        if (found) root.selectedSectionId = found.id
        openSettings()
    }

    function closeSettings(): void {
        if (QsServices.HyprMonitors.pendingRevert) {
            QsServices.HyprMonitors.revertChanges()
        }
        root.shouldShow = false
    }

    function selectRelative(delta: int): void {
        const list = root.filteredSections
        if (list.length === 0) return
        let idx = list.findIndex(s => s.id === root.selectedSectionId)
        if (idx < 0) idx = 0
        const nextIdx = (idx + delta + list.length) % list.length
        root.selectedSectionId = list[nextIdx].id
    }

    function refreshCurrent(): void {
        if (root.selectedSectionId === "displays") QsServices.HyprMonitors.refresh()
        else if (root.selectedSectionId === "audio") QsServices.Audio.refreshStatus()
        else if (root.selectedSectionId === "network") {
            QsServices.Network.refreshDevices()
            QsServices.Network.rescanWifi()
        } else if (root.selectedSectionId === "power") QsServices.PowerProfiles.updateActiveProfile()
        else if (root.selectedSectionId === "system") {
            QsServices.SystemUsage.updateSysStats()
            QsServices.SystemUsage.updateDisk()
        }
    }

    screen: Quickshell.screens[0]
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    margins {
        top: 12
        bottom: 12
        left: 12
        right: 12
    }

    color: "transparent"
    visible: shouldShow || panelContent.opacity > 0

    WlrLayershell.namespace: "quickshell"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shouldShow ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    FocusScope {
        id: panelContent
        anchors.fill: parent
        focus: true

        scale: root.shouldShow ? 1.0 : 0.96
        opacity: root.shouldShow ? 1.0 : 0.0

        Behavior on scale { NumberAnimation { duration: 280; easing.bezierCurve: Material3Anim.springGentle } }
        Behavior on opacity { NumberAnimation { duration: 200; easing.bezierCurve: Material3Anim.standard } }

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                if (root.searchQuery.length > 0) {
                    root.searchQuery = ""
                } else {
                    root.closeSettings()
                }
                event.accepted = true
            } else if (event.key === Qt.Key_Slash && !searchInput.activeFocus) {
                searchInput.forceActiveFocus()
                event.accepted = true
            }
        }

        Rectangle {
            id: surface
            anchors.fill: parent
            radius: 24
            color: Qt.rgba(pywal.surface.r, pywal.surface.g, pywal.surface.b, 0.80)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.08)
            clip: true

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 22
                spacing: 16

                // 1. Top Header Bar
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 14

                    Rectangle {
                        Layout.preferredWidth: 44
                        Layout.preferredHeight: 44
                        radius: 14
                        color: Qt.rgba(pywal.primary.r, pywal.primary.g, pywal.primary.b, 0.16)
                        border.width: 1
                        border.color: Qt.rgba(pywal.primary.r, pywal.primary.g, pywal.primary.b, 0.28)

                        Text {
                            anchors.centerIn: parent
                            text: "󰒓"
                            font.family: root.iconFont
                            font.pixelSize: 22
                            color: pywal.primary
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        RowLayout {
                            spacing: 10

                            Text {
                                text: "Configuration"
                                font.family: root.fontFamily
                                font.pixelSize: 20
                                font.weight: Font.Bold
                                color: pywal.foreground
                            }

                            Rectangle {
                                implicitWidth: expRow.implicitWidth + 14
                                implicitHeight: 22
                                radius: 11
                                color: Qt.rgba(pywal.warning.r, pywal.warning.g, pywal.warning.b, 0.16)
                                border.width: 1
                                border.color: Qt.rgba(pywal.warning.r, pywal.warning.g, pywal.warning.b, 0.35)

                                RowLayout {
                                    id: expRow
                                    anchors.centerIn: parent
                                    spacing: 4

                                    Text {
                                        text: "󰂓"
                                        font.family: root.iconFont
                                        font.pixelSize: 12
                                        color: pywal.warning
                                    }

                                    Text {
                                        text: "Experimental"
                                        font.family: root.fontFamily
                                        font.pixelSize: 10
                                        font.weight: Font.DemiBold
                                        color: pywal.warning
                                    }
                                }
                            }
                        }

                        Text {
                            text: "Hyprland • NixOS • Quickshell"
                            font.family: root.fontFamily
                            font.pixelSize: 12
                            color: pywal.onSurfaceMuted
                        }
                    }

                    SettingsButton {
                        icon: "󰑐"
                        label: "Refresh"
                        variant: "tonal"
                        onClicked: root.refreshCurrent()
                    }

                    SettingsButton {
                        icon: "󰅖"
                        label: "Close"
                        variant: "ghost"
                        onClicked: root.closeSettings()
                    }
                }

                // 2. Search Bar (inspired by dwm-titus, styled in Material 3)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 46
                    radius: 16
                    color: searchInput.activeFocus
                        ? Qt.rgba(pywal.surfaceContainerHigh.r, pywal.surfaceContainerHigh.g, pywal.surfaceContainerHigh.b, 0.90)
                        : Qt.rgba(pywal.surfaceContainer.r, pywal.surfaceContainer.g, pywal.surfaceContainer.b, 0.65)
                    border.width: 1
                    border.color: searchInput.activeFocus
                        ? Qt.rgba(pywal.primary.r, pywal.primary.g, pywal.primary.b, 0.55)
                        : Qt.rgba(1, 1, 1, 0.08)

                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 150 } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        spacing: 10

                        Text {
                            text: "󰍉"
                            font.family: root.iconFont
                            font.pixelSize: 20
                            color: searchInput.activeFocus ? pywal.primary : pywal.onSurfaceMuted
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            TextInput {
                                id: searchInput
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                                text: root.searchQuery
                                color: pywal.foreground
                                selectionColor: pywal.primary
                                selectedTextColor: pywal.background
                                font.family: root.fontFamily
                                font.pixelSize: 14
                                clip: true

                                onTextChanged: {
                                    root.searchQuery = text
                                    if (root.filteredSections.length > 0) {
                                        const stillVisible = root.filteredSections.some(s => s.id === root.selectedSectionId)
                                        if (!stillVisible) {
                                            root.selectedSectionId = root.filteredSections[0].id
                                        }
                                    }
                                }

                                Keys.onPressed: event => {
                                    if (event.key === Qt.Key_Down) {
                                        root.selectRelative(1)
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_Up) {
                                        root.selectRelative(-1)
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_Escape) {
                                        if (root.searchQuery.length > 0) {
                                            root.searchQuery = ""
                                        } else {
                                            root.closeSettings()
                                        }
                                        event.accepted = true
                                    }
                                }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: searchInput.text.length === 0
                                text: "Search sections... (↑/↓ to navigate, Esc to close)"
                                font.family: root.fontFamily
                                font.pixelSize: 13
                                color: pywal.onSurfaceMuted
                            }
                        }

                        Text {
                            visible: root.searchQuery.length > 0
                            text: "󰅖"
                            font.family: root.iconFont
                            font.pixelSize: 16
                            color: pywal.onSurfaceMuted

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.searchQuery = ""
                            }
                        }
                    }
                }

                // 3. Main Split Body (Left Category Rail + Right Content Pane)
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 16

                    // Left Navigation Rail
                    Rectangle {
                        Layout.preferredWidth: 268
                        Layout.fillHeight: true
                        radius: 20
                        color: Qt.rgba(pywal.surfaceContainer.r, pywal.surfaceContainer.g, pywal.surfaceContainer.b, 0.50)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.06)

                        ListView {
                            id: navList
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 6
                            clip: true
                            model: root.filteredSections

                            delegate: Rectangle {
                                id: navItem
                                required property var modelData
                                readonly property bool active: root.selectedSectionId === modelData.id

                                width: navList.width
                                height: 58
                                radius: 14
                                color: active
                                    ? Qt.rgba(modelData.accent.r, modelData.accent.g, modelData.accent.b, 0.18)
                                    : navMouse.containsMouse
                                        ? Qt.rgba(pywal.foreground.r, pywal.foreground.g, pywal.foreground.b, 0.06)
                                        : "transparent"
                                border.width: active ? 1 : 0
                                border.color: Qt.rgba(modelData.accent.r, modelData.accent.g, modelData.accent.b, 0.35)

                                Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 12

                                    Rectangle {
                                        Layout.preferredWidth: 36
                                        Layout.preferredHeight: 36
                                        radius: 11
                                        color: navItem.active
                                            ? navItem.modelData.accent
                                            : Qt.rgba(pywal.foreground.r, pywal.foreground.g, pywal.foreground.b, 0.07)

                                        Behavior on color { ColorAnimation { duration: 160 } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: navItem.modelData.icon
                                            font.family: root.iconFont
                                            font.pixelSize: 19
                                            color: navItem.active ? pywal.background : pywal.foreground
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        Text {
                                            Layout.fillWidth: true
                                            text: navItem.modelData.label
                                            font.family: root.fontFamily
                                            font.pixelSize: 13
                                            font.weight: navItem.active ? Font.DemiBold : Font.Medium
                                            color: navItem.active ? pywal.foreground : pywal.foreground
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: navItem.modelData.description
                                            font.family: root.fontFamily
                                            font.pixelSize: 10
                                            color: pywal.onSurfaceMuted
                                            elide: Text.ElideRight
                                        }
                                    }
                                }

                                MouseArea {
                                    id: navMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.selectedSectionId = navItem.modelData.id
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: navList.count === 0
                                text: "No matching sections"
                                font.family: root.fontFamily
                                font.pixelSize: 13
                                color: pywal.onSurfaceMuted
                            }
                        }
                    }

                    // Right Content Panel
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 20
                        color: Qt.rgba(pywal.surfaceContainer.r, pywal.surfaceContainer.g, pywal.surfaceContainer.b, 0.44)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.06)
                        clip: true

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 20
                            spacing: 14

                            // Section Header
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12

                                Rectangle {
                                    Layout.preferredWidth: 38
                                    Layout.preferredHeight: 38
                                    radius: 12
                                    color: Qt.rgba(root.currentSection.accent.r, root.currentSection.accent.g, root.currentSection.accent.b, 0.18)

                                    Text {
                                        anchors.centerIn: parent
                                        text: root.currentSection.icon
                                        font.family: root.iconFont
                                        font.pixelSize: 20
                                        color: root.currentSection.accent
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Text {
                                        text: root.currentSection.label
                                        font.family: root.fontFamily
                                        font.pixelSize: 18
                                        font.weight: Font.Bold
                                        color: pywal.foreground
                                    }

                                    Text {
                                        text: root.currentSection.description
                                        font.family: root.fontFamily
                                        font.pixelSize: 12
                                        color: pywal.onSurfaceMuted
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 1
                                color: Qt.rgba(pywal.foreground.r, pywal.foreground.g, pywal.foreground.b, 0.08)
                            }

                            // Deferred Pane Container
                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                Repeater {
                                    model: root.sections

                                    delegate: DeferredPane {
                                        required property var modelData
                                        anchors.fill: parent
                                        selected: root.selectedSectionId === modelData.id
                                        windowVisible: root.shouldShow
                                        source: Qt.resolvedUrl(modelData.source)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
