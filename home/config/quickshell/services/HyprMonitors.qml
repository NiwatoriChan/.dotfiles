pragma Singleton

import QtQuick 6.10
import Quickshell
import Quickshell.Io
import "." as QsServices

Singleton {
    id: root

    property var monitors: []
    property bool loading: false
    property string errorMessage: ""

    // Safe 15-second rollback state after applying display changes
    property bool pendingRevert: false
    property int revertSecondsLeft: 0
    property var _previousSnapshot: []

    function refresh(): void {
        if (queryProc.running) return
        root.loading = true
        root.errorMessage = ""
        queryProc.running = true
    }

    function _formatMonitorRule(mon): string {
        if (!mon || !mon.name) return ""
        if (mon.disabled) {
            return `${mon.name},disable`
        }
        const w = Math.round(mon.width ?? 1920)
        const h = Math.round(mon.height ?? 1080)
        const hz = Number(mon.refreshRate ?? 60).toFixed(2)
        const x = Math.round(mon.x ?? 0)
        const y = Math.round(mon.y ?? 0)
        const scale = Number(mon.scale ?? 1.0)
        const transform = Math.round(mon.transform ?? 0)
        return `${mon.name},${w}x${h}@${hz},${x}x${y},${scale},transform,${transform}`
    }

    function applyMonitor(name: string, width: int, height: int, refreshRate: real, x: int, y: int, scale: real, transform: int): void {
        // Save current snapshot for rollback if not already in a pending revert
        if (!root.pendingRevert) {
            root._previousSnapshot = root.monitors.map(m => ({
                name: m.name,
                width: m.width,
                height: m.height,
                refreshRate: m.refreshRate,
                x: m.x,
                y: m.y,
                scale: m.scale,
                transform: m.transform,
                disabled: m.disabled ?? false
            }))
        }

        const rule = _formatMonitorRule({
            name: name,
            width: width,
            height: height,
            refreshRate: refreshRate,
            x: x,
            y: y,
            scale: scale,
            transform: transform,
            disabled: false
        })

        QsServices.Logger.info("HyprMonitors", `Applying monitor rule: ${rule}`)
        applyProc.exec(["hyprctl", "keyword", "monitor", rule])

        root.pendingRevert = true
        root.revertSecondsLeft = 15
        revertTimer.restart()
    }

    function confirmChanges(): void {
        revertTimer.stop()
        root.pendingRevert = false
        root.revertSecondsLeft = 0
        root._previousSnapshot = []
        QsServices.Logger.info("HyprMonitors", "Monitor changes confirmed")
    }

    function revertChanges(): void {
        revertTimer.stop()
        if (!root.pendingRevert || root._previousSnapshot.length === 0) {
            root.pendingRevert = false
            root.revertSecondsLeft = 0
            return
        }

        QsServices.Logger.warn("HyprMonitors", "Reverting monitor changes to previous snapshot")
        for (let i = 0; i < root._previousSnapshot.length; i++) {
            const rule = _formatMonitorRule(root._previousSnapshot[i])
            if (rule.length > 0) {
                Quickshell.execDetached(["hyprctl", "keyword", "monitor", rule])
            }
        }

        root.pendingRevert = false
        root.revertSecondsLeft = 0
        root._previousSnapshot = []
        delayedRefresh.restart()
    }

    Timer {
        id: revertTimer
        interval: 1000
        repeat: true
        onTriggered: {
            root.revertSecondsLeft -= 1
            if (root.revertSecondsLeft <= 0) {
                root.revertChanges()
            }
        }
    }

    Timer {
        id: delayedRefresh
        interval: 400
        repeat: false
        onTriggered: root.refresh()
    }

    Process {
        id: applyProc
        onExited: code => {
            if (code !== 0) {
                root.errorMessage = "Failed to apply monitor configuration via hyprctl"
            }
            delayedRefresh.restart()
        }
    }

    Process {
        id: queryProc
        command: ["hyprctl", "monitors", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false
                try {
                    const parsed = JSON.parse(text)
                    if (Array.isArray(parsed)) {
                        root.monitors = parsed
                        root.errorMessage = ""
                    } else {
                        root.monitors = []
                        root.errorMessage = "Unexpected hyprctl monitors output"
                    }
                } catch (e) {
                    root.monitors = []
                    root.errorMessage = "Hyprland monitors unavailable"
                    QsServices.Logger.warn("HyprMonitors", `Parse failed: ${e?.message ?? e}`)
                }
            }
        }
        onExited: code => {
            if (code !== 0) {
                root.loading = false
                root.errorMessage = "hyprctl monitors failed (is Hyprland running?)"
            }
        }
    }
}
