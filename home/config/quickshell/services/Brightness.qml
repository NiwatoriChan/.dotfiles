pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root
    
    property real brightness: 0.5
    property real maxBrightness: 1.0
    
    // Alias for easier access
    readonly property real level: brightness
    readonly property int percentage: Math.round(brightness * 100)
    
    property string _backlightDevice: ""
    property bool _useDdc: false
    property int _pendingDdcPercent: -1
    readonly property string backlightPath: _backlightDevice !== "" ? `/sys/class/backlight/${_backlightDevice}/brightness` : ""
    readonly property string maxBrightnessPath: _backlightDevice !== "" ? `/sys/class/backlight/${_backlightDevice}/max_brightness` : ""
    
    property int currentValue: 0
    property int maxValue: 255

    property bool _isUserSetting: false

    Timer {
        id: cooldownTimer
        interval: 350
        running: false
        repeat: false
        onTriggered: {
            root._isUserSetting = false
            root.readBrightness()
        }
    }

    Timer {
        id: ddcSetTimer
        interval: 80
        running: false
        repeat: false
        onTriggered: {
            if (root._pendingDdcPercent >= 0) {
                Quickshell.execDetached(["ddcutil", "--model", "LG QHD", "setvcp", "10", String(root._pendingDdcPercent)])
                root._pendingDdcPercent = -1
            }
        }
    }

    Component.onCompleted: {
        detectBacklightDevice()
    }

    function detectBacklightDevice() {
        detectProc.running = true
    }
    
    function readMaxBrightness() {
        if (maxBrightnessPath === "") return
        maxBrightnessProcess.command = ["cat", maxBrightnessPath]
        maxBrightnessProcess.running = true
    }

    function readBrightness() {
        if (_isUserSetting) return
        if (_useDdc) {
            if (!brightnessProcess.running) {
                brightnessProcess.command = ["ddcutil", "--model", "LG QHD", "getvcp", "10", "--brief"]
                brightnessProcess.running = true
            }
            return
        }
        if (backlightPath === "") return
        if (!brightnessProcess.running) {
            brightnessProcess.command = ["cat", backlightPath]
            brightnessProcess.running = true
        }
    }
    
    function setBrightness(value) {
        // Clamp between 0.01 and 1.0
        const newValue = Math.max(0.01, Math.min(1.0, value))
        _isUserSetting = true
        cooldownTimer.restart()
        root.brightness = newValue
        if (maxValue > 0) {
            root.currentValue = Math.round(newValue * maxValue)
        }

        const percent = Math.round(newValue * 100)
        if (_useDdc) {
            _pendingDdcPercent = percent
            ddcSetTimer.restart()
        } else {
            Quickshell.execDetached(["brightnessctl", "set", `${percent}%`])
        }
    }
    
    function increaseBrightness() {
        setBrightness(Math.min(1.0, Math.round((brightness + 0.05) * 100) / 100))
    }
    
    function decreaseBrightness() {
        setBrightness(Math.max(0.01, Math.round((brightness - 0.05) * 100) / 100))
    }
    
    // Read max brightness device
    Process {
        id: detectProc
        command: ["sh", "-c", "dev=$(ls -1 /sys/class/backlight 2>/dev/null | head -n 1); if [ -n \"$dev\" ]; then echo \"backlight:$dev\"; elif command -v ddcutil >/dev/null 2>&1; then echo \"ddc\"; else echo \"none\"; fi"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                const res = text.trim()
                if (res.startsWith("backlight:")) {
                    root._backlightDevice = res.slice("backlight:".length)
                    root._useDdc = false
                    updateTimer.interval = 200
                    root.readMaxBrightness()
                    root.readBrightness()
                    updateTimer.start()
                } else if (res === "ddc") {
                    root._backlightDevice = ""
                    root._useDdc = true
                    root.maxValue = 100
                    updateTimer.interval = 5000
                    root.readBrightness()
                    updateTimer.start()
                } else {
                    root._backlightDevice = ""
                    root._useDdc = false
                    updateTimer.stop()
                }
            }
        }
    }

    Process {
        id: maxBrightnessProcess
        running: false
        
        stdout: SplitParser {
            onRead: data => {
                const value = parseInt(data.trim())
                if (!isNaN(value) && value > 0) {
                    maxValue = value
                    readBrightness()
                }
            }
        }
    }
    
    // Read current brightness
    Process {
        id: brightnessProcess
        running: false
        
        stdout: SplitParser {
            onRead: data => {
                if (root._isUserSetting) return
                const line = data.trim()
                if (root._useDdc) {
                    const parts = line.split(/\s+/)
                    // Format: VCP 10 C <current> <max>
                    if (parts.length >= 5 && parts[0] === "VCP") {
                        const value = parseInt(parts[3])
                        const max = parseInt(parts[4])
                        if (!isNaN(max) && max > 0) maxValue = max
                        if (!isNaN(value) && maxValue > 0) {
                            currentValue = value
                            brightness = Math.max(0.01, Math.min(1.0, value / maxValue))
                        }
                    }
                    return
                }
                const value = parseInt(line)
                if (!isNaN(value)) {
                    currentValue = value
                    if (maxValue > 0) {
                        brightness = Math.max(0.01, Math.min(1.0, value / maxValue))
                    }
                }
            }
        }
    }
    
    // Responsive update timer for external brightness changes (200ms)
    Timer {
        id: updateTimer
        interval: 200
        repeat: true
        triggeredOnStart: true
        onTriggered: readBrightness()
    }
}
