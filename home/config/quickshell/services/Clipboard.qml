pragma Singleton
import QtQuick 6.10
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool available: false
    property var items: []  // [{ id: "12", text: "...", isBinary: false }]
    property bool loading: false

    function checkAvailable() {
        checkProc.running = true
    }

    function refresh() {
        if (!available) {
            checkAvailable()
            return
        }
        loading = true
        listProc.running = true
    }

    function copyItem(entry) {
        if (!entry || !available) return
        // cliphist decode expects the exact line (id + tab + text) or id via stdin
        Quickshell.execDetached(["sh", "-c", "printf '%s\\n' \"$1\" | cliphist decode | wl-copy", "sh", entry.raw])
    }

    function deleteItem(entry) {
        if (!entry || !available) return
        deleteProc.exec(["sh", "-c", "printf '%s\\n' \"$1\" | cliphist delete", "sh", entry.raw])
    }

    function wipeAll() {
        if (!available) return
        wipeProc.exec(["cliphist", "wipe"])
    }

    Process {
        id: checkProc
        command: ["sh", "-c", "command -v cliphist >/dev/null 2>&1 && echo 1 || echo 0"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.available = text.trim() === "1"
                if (root.available) {
                    root.refresh()
                }
            }
        }
    }

    Process {
        id: listProc
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n").filter(l => l.length > 0)
                root.items = lines.slice(0, 200).map(raw => {
                    const tabIdx = raw.indexOf("\t")
                    const id = tabIdx >= 0 ? raw.slice(0, tabIdx) : raw
                    const body = tabIdx >= 0 ? raw.slice(tabIdx + 1) : raw
                    const isBinary = body.startsWith("[[ binary data")
                    return { id: id, text: body, raw: raw, isBinary: isBinary }
                })
                root.loading = false
            }
        }
    }

    Process {
        id: deleteProc
        onExited: root.refresh()
    }

    Process {
        id: wipeProc
        onExited: root.refresh()
    }

    Component.onCompleted: checkAvailable()
}
