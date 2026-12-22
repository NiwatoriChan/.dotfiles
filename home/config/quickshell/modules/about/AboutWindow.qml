import QtQuick 6.10
import QtQuick.Layouts
import QtQuick.Controls 6.10
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services
import "../../components/effects"

PanelWindow {
    id: root

    property bool shouldShow: false
    property bool copiedInfo: false
    property bool refreshing: false

    // Static OS / Software info
    property string hostName: "..."
    property string kernelVersion: "..."
    property string osPrettyName: "NixOS"
    property string archName: "..."
    property string nixGeneration: ""
    property string uptimeText: "..."
    property string qsVersion: ""
    property string hyprVersion: ""
    property string themeText: ""
    property string iconsText: ""
    property string cursorText: ""
    property string fontText: ""
    property string localeText: ""
    property string localIpText: ""
    property string packagesText: ""

    // Static Hardware info
    property string cpuModel: "..."
    property int cpuPhysicalCores: 0
    property int cpuLogicalCores: 0
    property string cpuMaxFreq: ""
    property string gpuModel: ""
    property string gpuDriver: ""
    property string gpuType: ""
    property var displays: []
    property var physicalDisks: []
    property var diskMounts: []

    // Aggregate storage totals (bytes)
    property real totalDiskSize: 0
    property real totalDiskUsed: 0
    property real totalDiskAvail: 0
    readonly property real totalDiskPct: totalDiskSize > 0 ? Math.min(1, totalDiskUsed / totalDiskSize) : 0

    // Live telemetry
    property real cpuPerc: 0
    property real cpuTempC: -1
    property real memUsedBytes: 0
    property real memTotalBytes: 1
    readonly property real memPerc: memTotalBytes > 0 ? Math.min(1, memUsedBytes / memTotalBytes) : 0
    property real swapUsedBytes: 0
    property real swapTotalBytes: 0
    readonly property real swapPerc: swapTotalBytes > 0 ? Math.min(1, swapUsedBytes / swapTotalBytes) : 0
    property bool hasGpuMetrics: false
    property real gpuPerc: 0
    property real gpuTempC: -1
    property real gpuJunctionTempC: -1
    property real gpuVramUsedBytes: 0
    property real gpuVramTotalBytes: 0
    readonly property real gpuVramPerc: gpuVramTotalBytes > 0 ? Math.min(1, gpuVramUsedBytes / gpuVramTotalBytes) : 0
    property real nvmeTempC: -1
    property string loadAvgText: ""
    property real netDownBps: 0
    property real netUpBps: 0

    // Rolling history (last 40 samples)
    readonly property int maxHistory: 40
    property var cpuHistory: []
    property var memHistory: []
    property var gpuHistory: []

    // Internal delta trackers
    property real _lastCpuIdle: -1
    property real _lastCpuTotal: -1
    property real _lastRxBytes: -1
    property real _lastTxBytes: -1
    property real _lastNetMs: 0
    property real _cpuPeak: 0
    property real _memPeak: 0
    property real _gpuPeak: 0

    visible: shouldShow || card.opacity > 0.01

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.namespace: "quickshell-about"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shouldShow ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    function rgbaCss(c, a) {
        const r = Math.round(c.r * 255)
        const g = Math.round(c.g * 255)
        const b = Math.round(c.b * 255)
        return `rgba(${r},${g},${b},${a})`
    }

    function usageColor(ratio, baseColor) {
        if (ratio >= 0.85) return Pywal.error
        if (ratio >= 0.65) return Pywal.warning
        return baseColor
    }

    function diskSegmentColor(idx) {
        const palette = [Pywal.primary, Pywal.secondary, Pywal.tertiary, Pywal.info, Pywal.success]
        return palette[idx % palette.length]
    }

    function formatBytes(bytes) {
        if (!isFinite(bytes) || bytes < 0) return "0 B"
        const units = ["B", "KiB", "MiB", "GiB", "TiB", "PiB"]
        let val = bytes
        let i = 0
        while (val >= 1024 && i < units.length - 1) {
            val /= 1024
            i++
        }
        const digits = i === 0 ? 0 : (val >= 100 ? 0 : (val >= 10 ? 1 : 2))
        return `${val.toFixed(digits)} ${units[i]}`
    }

    function formatSpeed(bps) {
        if (!isFinite(bps) || bps <= 0) return "0 B/s"
        if (bps >= 1024 * 1024) return `${(bps / (1024 * 1024)).toFixed(1)} MiB/s`
        if (bps >= 1024) return `${(bps / 1024).toFixed(0)} KiB/s`
        return `${Math.round(bps)} B/s`
    }

    function shortMount(path) {
        const home = Quickshell.env("HOME") || ""
        if (home.length > 0 && path.startsWith(home + "/")) {
            return "~" + path.slice(home.length)
        }
        return path
    }

    function parseSections(raw) {
        const out = {}
        let current = ""
        const lines = raw.split("\n")
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i]
            const m = line.match(/^===([A-Z0-9_]+)===$/)
            if (m) {
                current = m[1]
                out[current] = []
            } else if (current) {
                out[current].push(line)
            }
        }
        for (const k in out) {
            out[k] = out[k].join("\n").trim()
        }
        return out
    }

    function refreshAll() {
        root.refreshing = true
        if (!staticInfoProc.running) staticInfoProc.running = true
        if (!diskProc.running) diskProc.running = true
        pollLive()
    }

    function pollLive() {
        if (!livePollProc.running) livePollProc.running = true
    }

    function openMenu() {
        const mon = Hypr.focusedMonitor
        if (mon && mon.name) {
            const found = Quickshell.screens.find(s => s.name === mon.name)
            if (found) root.screen = found
        }
        root._lastCpuIdle = -1
        root._lastCpuTotal = -1
        root._lastRxBytes = -1
        root._lastTxBytes = -1
        root._lastNetMs = 0
        root.cpuHistory = []
        root.memHistory = []
        root.gpuHistory = []
        root._cpuPeak = 0
        root._memPeak = 0
        root._gpuPeak = 0
        root.shouldShow = true
        refreshAll()
        quickFirstSampleTimer.restart()
    }

    function closeMenu() {
        root.shouldShow = false
        quickFirstSampleTimer.stop()
    }

    function toggleMenu() {
        if (shouldShow) closeMenu()
        else openMenu()
    }

    function copyInfo() {
        const lines = [
            `Desktop: Niwa Desktop v0.3`,
            `OS: ${root.osPrettyName} (${root.archName})${root.nixGeneration ? " • Gen " + root.nixGeneration : ""}`,
            `Host: ${root.hostName}`,
            `Kernel: ${root.kernelVersion}`,
            `Uptime: ${root.uptimeText}`,
            `CPU: ${root.cpuModel}${root.cpuLogicalCores > 0 ? ` (${root.cpuPhysicalCores}C/${root.cpuLogicalCores}T)` : ""}${root.cpuMaxFreq ? ` @ ${root.cpuMaxFreq}` : ""}`,
            `GPU: ${root.gpuModel || "Unknown"}${root.gpuDriver ? ` (${root.gpuDriver})` : ""}`,
            `Memory: ${root.formatBytes(root.memUsedBytes)} / ${root.formatBytes(root.memTotalBytes)} (${Math.round(root.memPerc * 100)}%)`,
        ]
        if (root.swapTotalBytes > 0) {
            lines.push(`Swap: ${root.formatBytes(root.swapUsedBytes)} / ${root.formatBytes(root.swapTotalBytes)} (${Math.round(root.swapPerc * 100)}%)`)
        }
        for (let i = 0; i < root.displays.length; i++) {
            const d = root.displays[i]
            lines.push(`Display (${d.label}): ${d.detail}`)
        }
        for (let i = 0; i < root.diskMounts.length; i++) {
            const m = root.diskMounts[i]
            lines.push(`Disk (${m.mount}): ${root.formatBytes(m.used)} / ${root.formatBytes(m.size)} (${m.pctInt}%) - ${m.fstype} (${root.formatBytes(m.avail)} free)`)
        }
        if (root.hyprVersion) lines.push(`Compositor: Hyprland ${root.hyprVersion}`)
        if (root.qsVersion) lines.push(`Shell: ${root.qsVersion}`)
        if (root.packagesText) lines.push(`Packages: ${root.packagesText}`)
        if (root.localIpText) lines.push(`Local IP: ${root.localIpText}`)
        if (root.localeText) lines.push(`Locale: ${root.localeText}`)

        Quickshell.execDetached(["sh", "-c", "printf '%s\\n' \"$1\" | wl-copy", "sh", lines.join("\n")])
        root.copiedInfo = true
        copiedResetTimer.restart()
    }

    // Grab a second CPU/net sample shortly after opening so deltas populate immediately
    Timer {
        id: quickFirstSampleTimer
        interval: 350
        repeat: false
        onTriggered: if (root.shouldShow) root.pollLive()
    }

    Timer {
        id: livePollTimer
        interval: 1500
        repeat: true
        running: root.shouldShow
        onTriggered: root.pollLive()
    }

    Timer {
        id: diskPollTimer
        interval: 10000
        repeat: true
        running: root.shouldShow
        onTriggered: if (!diskProc.running) diskProc.running = true
    }

    Timer {
        id: copiedResetTimer
        interval: 2000
        repeat: false
        onTriggered: root.copiedInfo = false
    }

    // One-shot static system/hardware probe
    Process {
        id: staticInfoProc
        command: ["sh", "-c",
            "printf '===HOST===\\n%s\\n' \"$(hostname)\";" +
            "printf '===KERNEL===\\n%s\\n' \"$(uname -r)\";" +
            "printf '===ARCH===\\n%s\\n' \"$(uname -m)\";" +
            "printf '===OS===\\n%s\\n' \"$(grep -m1 '^PRETTY_NAME=' /etc/os-release 2>/dev/null | cut -d= -f2- | tr -d '\"')\";" +
            "printf '===GEN===\\n%s\\n' \"$(readlink /nix/var/nix/profiles/system 2>/dev/null | sed -n 's/.*system-\\([0-9]*\\)-link/\\1/p')\";" +
            "printf '===QS===\\n%s\\n' \"$(quickshell --version 2>/dev/null | head -n1)\";" +
            "printf '===HYPRVER===\\n'; hyprctl version -j 2>/dev/null || true; echo;" +
            "printf '===MONITORS===\\n'; hyprctl monitors -j 2>/dev/null || true; echo;" +
            "printf '===LSBLK===\\n'; lsblk -J -b -d -o NAME,MODEL,SIZE,TYPE,TRAN 2>/dev/null || true; echo;" +
            "printf '===FASTFETCH===\\n'; fastfetch -s cpu:gpu:packages:theme:icons:cursor:font:locale:localip --format json 2>/dev/null || true; echo;"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const s = root.parseSections(text)
                if (s.HOST) root.hostName = s.HOST
                if (s.KERNEL) root.kernelVersion = s.KERNEL
                if (s.ARCH) root.archName = s.ARCH
                if (s.OS) root.osPrettyName = s.OS
                if (s.GEN) root.nixGeneration = s.GEN
                if (s.QS) root.qsVersion = s.QS.replace(/,.*$/, "").trim()

                if (s.HYPRVER) {
                    try {
                        const hv = JSON.parse(s.HYPRVER)
                        if (hv.tag) root.hyprVersion = hv.tag
                        else if (hv.version) root.hyprVersion = hv.version
                    } catch (e) {}
                }

                if (s.MONITORS) {
                    try {
                        const mons = JSON.parse(s.MONITORS)
                        if (Array.isArray(mons)) {
                            root.displays = mons.map(m => {
                                const w = m.width || 0
                                const h = m.height || 0
                                const hz = m.refreshRate ? Math.round(m.refreshRate) : 0
                                const pw = m.physicalWidth || 0
                                const ph = m.physicalHeight || 0
                                const diagIn = (pw > 0 && ph > 0)
                                    ? ` · ${Math.round(Math.hypot(pw, ph) / 25.4)}\"`
                                    : ""
                                const desc = (m.description || "").replace(/^LG Electronics\s+/i, "").replace(/\s+0x[0-9A-Fa-f]+$/, "").trim()
                                const scaleStr = (m.scale && Math.abs(m.scale - 1) > 0.01) ? ` @ ${m.scale}x` : ""
                                return {
                                    label: desc || m.name || "Display",
                                    port: m.name || "",
                                    detail: `${w}×${h} · ${hz} Hz${diagIn}${scaleStr}`
                                }
                            })
                        }
                    } catch (e) {}
                }

                if (s.LSBLK) {
                    try {
                        const obj = JSON.parse(s.LSBLK)
                        const devs = (obj && Array.isArray(obj.blockdevices)) ? obj.blockdevices : []
                        root.physicalDisks = devs
                            .filter(d => d.type === "disk" && Number(d.size) > 0)
                            .map(d => ({
                                name: d.name || "",
                                model: (d.model || d.name || "Drive").trim(),
                                size: Number(d.size) || 0,
                                tran: (d.tran || "").toUpperCase()
                            }))
                    } catch (e) {}
                }

                if (s.FASTFETCH) {
                    try {
                        const items = JSON.parse(s.FASTFETCH)
                        if (Array.isArray(items)) {
                            for (let i = 0; i < items.length; i++) {
                                const it = items[i]
                                const r = it.result
                                if (!r) continue
                                if (it.type === "CPU") {
                                    if (r.cpu) root.cpuModel = r.cpu
                                    if (r.cores) {
                                        root.cpuPhysicalCores = r.cores.physical || 0
                                        root.cpuLogicalCores = r.cores.logical || 0
                                    }
                                    if (r.frequency && r.frequency.max) {
                                        root.cpuMaxFreq = `${(r.frequency.max / 1000).toFixed(2)} GHz`
                                    }
                                } else if (it.type === "GPU" && Array.isArray(r) && r.length > 0) {
                                    const g = r[0]
                                    if (g.name) root.gpuModel = g.name
                                    if (g.driver) root.gpuDriver = g.driver
                                    if (g.type) root.gpuType = g.type
                                } else if (it.type === "Packages") {
                                    const parts = []
                                    if (r.nixSystem) parts.push(`${r.nixSystem} sys`)
                                    if (r.nixUser) parts.push(`${r.nixUser} user`)
                                    const flat = (r.flatpakSystem || 0) + (r.flatpakUser || 0)
                                    if (flat > 0) parts.push(`${flat} flatpak`)
                                    if (r.appimage) parts.push(`${r.appimage} appimage`)
                                    root.packagesText = parts.length > 0 ? `${r.all || 0} (${parts.join(", ")})` : String(r.all || 0)
                                } else if (it.type === "Theme") {
                                    root.themeText = [r.theme1, r.theme2].filter(Boolean).join(" · ")
                                } else if (it.type === "Icons") {
                                    root.iconsText = [r.icons1, r.icons2].filter(Boolean).join(" · ")
                                } else if (it.type === "Cursor") {
                                    root.cursorText = r.theme ? `${r.theme}${r.size ? ` (${r.size}px)` : ""}` : ""
                                } else if (it.type === "Font") {
                                    root.fontText = r.display || ""
                                } else if (it.type === "Locale") {
                                    root.localeText = String(r)
                                } else if (it.type === "LocalIp" && Array.isArray(r) && r.length > 0) {
                                    const ip = r[0]
                                    root.localIpText = ip.ipv4 ? `${ip.ipv4}${ip.name ? ` (${ip.name})` : ""}` : ""
                                }
                            }
                        }
                    } catch (e) {}
                }

                root.refreshing = false
            }
        }
    }

    // Disk partition usage probe (runs on open + every 10s while visible)
    Process {
        id: diskProc
        command: ["df", "-B1", "-T", "-P",
            "-x", "tmpfs", "-x", "devtmpfs", "-x", "squashfs",
            "-x", "overlay", "-x", "efivarfs", "-x", "fuse.portal",
            "-x", "fuse.gvfsd-fuse", "-x", "autofs", "-x", "ramfs"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n")
                const seenSources = {}
                const parsed = []
                let sumSize = 0
                let sumUsed = 0
                let sumAvail = 0

                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i].trim()
                    if (!line || line.startsWith("Filesystem")) continue
                    const m = line.match(/^(\S+)\s+(\S+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)%\s+(.+)$/)
                    if (!m) continue
                    const source = m[1]
                    const fstype = m[2]
                    const size = parseFloat(m[3]) || 0
                    const used = parseFloat(m[4]) || 0
                    const avail = parseFloat(m[5]) || 0
                    const pctInt = parseInt(m[6]) || 0
                    const mount = m[7].trim()

                    if (size <= 0) continue
                    if (source.startsWith("/dev/loop")) continue
                    if (seenSources[source]) continue
                    seenSources[source] = true

                    parsed.push({
                        source: source,
                        fstype: fstype,
                        size: size,
                        used: used,
                        avail: avail,
                        pctInt: pctInt,
                        pct: Math.max(0, Math.min(1, pctInt / 100)),
                        mount: mount
                    })
                    sumSize += size
                    sumUsed += used
                    sumAvail += avail
                }

                // Sort: / and /home first, then largest drives
                parsed.sort((a, b) => {
                    const rank = p => p === "/" ? 0 : (p === "/home" ? 1 : (p === "/nix" ? 2 : (p === "/boot" ? 4 : 3)))
                    const ra = rank(a.mount)
                    const rb = rank(b.mount)
                    if (ra !== rb) return ra - rb
                    return b.size - a.size
                })

                root.diskMounts = parsed
                root.totalDiskSize = sumSize
                root.totalDiskUsed = sumUsed
                root.totalDiskAvail = sumAvail
            }
        }
    }

    // Lightweight live telemetry poll (only runs while popup is open)
    Process {
        id: livePollProc
        command: ["sh", "-c",
            "printf '===CPU===\\n'; head -n1 /proc/stat;" +
            "printf '===LOAD===\\n'; cat /proc/loadavg;" +
            "printf '===UP===\\n'; uptime -p 2>/dev/null || true;" +
            "printf '===MEM===\\n'; free -b;" +
            "printf '===NET===\\n'; awk 'NR>2 && $1 !~ /^lo:/ {rx+=$2; tx+=$10} END {print rx+0, tx+0}' /proc/net/dev;" +
            "printf '===GPU===\\n';" +
            "found_gpu=0;" +
            "for c in /sys/class/drm/card[0-9]; do " +
            "  if [ -r \"$c/device/gpu_busy_percent\" ]; then " +
            "    printf 'amd %s %s %s\\n' \"$(cat \"$c/device/gpu_busy_percent\" 2>/dev/null || echo 0)\" \"$(cat \"$c/device/mem_info_vram_used\" 2>/dev/null || echo 0)\" \"$(cat \"$c/device/mem_info_vram_total\" 2>/dev/null || echo 0)\";" +
            "    found_gpu=1; break;" +
            "  fi;" +
            "done;" +
            "if [ \"$found_gpu\" -eq 0 ] && command -v nvidia-smi >/dev/null 2>&1; then " +
            "  nv=$(nvidia-smi --query-gpu=utilization.gpu,temperature.gpu,memory.used,memory.total --format=csv,noheader,nounits 2>/dev/null | head -n1);" +
            "  [ -n \"$nv\" ] && printf 'nvidia %s\\n' \"$nv\";" +
            "fi;" +
            "printf '===TEMP===\\n';" +
            "for h in /sys/class/hwmon/hwmon*; do " +
            "  [ -r \"$h/name\" ] || continue;" +
            "  n=$(cat \"$h/name\" 2>/dev/null);" +
            "  case \"$n\" in " +
            "    k10temp|coretemp|zenpower) [ -r \"$h/temp1_input\" ] && printf 'cpu %s\\n' \"$(cat \"$h/temp1_input\")\" ;;" +
            "    amdgpu) [ -r \"$h/temp1_input\" ] && printf 'gpu_edge %s\\n' \"$(cat \"$h/temp1_input\")\"; [ -r \"$h/temp2_input\" ] && printf 'gpu_junc %s\\n' \"$(cat \"$h/temp2_input\")\" ;;" +
            "    nvme) [ -r \"$h/temp1_input\" ] && printf 'nvme %s\\n' \"$(cat \"$h/temp1_input\")\" ;;" +
            "  esac;" +
            "done"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const s = root.parseSections(text)

                // CPU delta
                let newCpu = root.cpuPerc
                let haveCpuSample = false
                if (s.CPU) {
                    const p = s.CPU.trim().split(/\s+/)
                    if (p.length >= 5) {
                        const user = parseFloat(p[1]) || 0
                        const nice = parseFloat(p[2]) || 0
                        const sys = parseFloat(p[3]) || 0
                        const idle = parseFloat(p[4]) || 0
                        const iowait = parseFloat(p[5]) || 0
                        const irq = parseFloat(p[6]) || 0
                        const softirq = parseFloat(p[7]) || 0
                        const total = user + nice + sys + idle + iowait + irq + softirq
                        const idleAll = idle + iowait
                        if (root._lastCpuTotal > 0) {
                            const dt = total - root._lastCpuTotal
                            const di = idleAll - root._lastCpuIdle
                            if (dt > 0) {
                                newCpu = Math.max(0, Math.min(1, 1 - di / dt))
                                root.cpuPerc = newCpu
                                haveCpuSample = true
                            }
                        }
                        root._lastCpuIdle = idleAll
                        root._lastCpuTotal = total
                    }
                }

                if (s.LOAD) {
                    const lp = s.LOAD.trim().split(/\s+/)
                    if (lp.length >= 3) {
                        root.loadAvgText = `${lp[0]} · ${lp[1]} · ${lp[2]}`
                    }
                }

                if (s.UP) root.uptimeText = s.UP

                if (s.MEM) {
                    const ml = s.MEM.split("\n")
                    for (let i = 0; i < ml.length; i++) {
                        const p = ml[i].trim().split(/\s+/)
                        if (p[0] === "Mem:" && p.length >= 3) {
                            root.memTotalBytes = parseFloat(p[1]) || 1
                            root.memUsedBytes = parseFloat(p[2]) || 0
                        } else if (p[0] === "Swap:" && p.length >= 3) {
                            root.swapTotalBytes = parseFloat(p[1]) || 0
                            root.swapUsedBytes = parseFloat(p[2]) || 0
                        }
                    }
                }

                if (s.NET) {
                    const np = s.NET.trim().split(/\s+/)
                    if (np.length >= 2) {
                        const rx = parseFloat(np[0]) || 0
                        const tx = parseFloat(np[1]) || 0
                        const now = Date.now()
                        if (root._lastNetMs > 0 && now > root._lastNetMs) {
                            const sec = (now - root._lastNetMs) / 1000
                            root.netDownBps = Math.max(0, (rx - root._lastRxBytes) / sec)
                            root.netUpBps = Math.max(0, (tx - root._lastTxBytes) / sec)
                        }
                        root._lastRxBytes = rx
                        root._lastTxBytes = tx
                        root._lastNetMs = now
                    }
                }

                if (s.GPU) {
                    const gl = s.GPU.trim()
                    if (gl.startsWith("amd ")) {
                        const gp = gl.split(/\s+/)
                        root.hasGpuMetrics = true
                        root.gpuPerc = Math.max(0, Math.min(1, (parseFloat(gp[1]) || 0) / 100))
                        root.gpuVramUsedBytes = parseFloat(gp[2]) || 0
                        root.gpuVramTotalBytes = parseFloat(gp[3]) || 0
                    } else if (gl.startsWith("nvidia ")) {
                        const np = gl.slice(7).split(",").map(x => x.trim())
                        if (np.length >= 4) {
                            root.hasGpuMetrics = true
                            root.gpuPerc = Math.max(0, Math.min(1, (parseFloat(np[0]) || 0) / 100))
                            root.gpuTempC = parseFloat(np[1]) || -1
                            root.gpuVramUsedBytes = (parseFloat(np[2]) || 0) * 1024 * 1024
                            root.gpuVramTotalBytes = (parseFloat(np[3]) || 0) * 1024 * 1024
                        }
                    }
                }

                if (s.TEMP) {
                    const tl = s.TEMP.split("\n")
                    for (let i = 0; i < tl.length; i++) {
                        const tp = tl[i].trim().split(/\s+/)
                        if (tp.length < 2) continue
                        const c = (parseFloat(tp[1]) || 0) / 1000
                        if (tp[0] === "cpu") root.cpuTempC = c
                        else if (tp[0] === "gpu_edge") root.gpuTempC = c
                        else if (tp[0] === "gpu_junc") root.gpuJunctionTempC = c
                        else if (tp[0] === "nvme") root.nvmeTempC = c
                    }
                }

                // Append to rolling history once we have a real sample
                if (haveCpuSample || root.memHistory.length === 0) {
                    const nextCpu = root.cpuHistory.concat([haveCpuSample ? newCpu : 0]).slice(-root.maxHistory)
                    const nextMem = root.memHistory.concat([root.memPerc]).slice(-root.maxHistory)
                    const nextGpu = root.gpuHistory.concat([root.hasGpuMetrics ? root.gpuPerc : 0]).slice(-root.maxHistory)
                    root.cpuHistory = nextCpu
                    root.memHistory = nextMem
                    root.gpuHistory = nextGpu

                    if (haveCpuSample && newCpu > root._cpuPeak) root._cpuPeak = newCpu
                    if (root.memPerc > root._memPeak) root._memPeak = root.memPerc
                    if (root.hasGpuMetrics && root.gpuPerc > root._gpuPeak) root._gpuPeak = root.gpuPerc
                }
            }
        }
    }

    // Inline radial donut gauge
    component DonutGauge: Rectangle {
        id: gauge
        property string title: ""
        property string valueText: "0%"
        property string subText: ""
        property real ratio: 0
        property color accent: Pywal.primary
        property real animRatio: ratio

        Behavior on animRatio {
            NumberAnimation { duration: 420; easing.type: Easing.OutCubic }
        }

        onAnimRatioChanged: ringCanvas.requestPaint()
        onAccentChanged: ringCanvas.requestPaint()

        Layout.fillWidth: true
        implicitHeight: 132
        radius: 16
        color: Qt.alpha(Pywal.surfaceContainerHigh, 0.48)
        border.width: 1
        border.color: Qt.alpha(Pywal.outlineVariant, 0.28)

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 6

            Item {
                Layout.alignment: Qt.AlignHCenter
                width: 78
                height: 78

                Canvas {
                    id: ringCanvas
                    anchors.fill: parent
                    antialiasing: true
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    Component.onCompleted: requestPaint()

                    onPaint: {
                        const ctx = getContext("2d")
                        const w = width
                        const h = height
                        ctx.clearRect(0, 0, w, h)
                        const cx = w / 2
                        const cy = h / 2
                        const r = Math.min(w, h) / 2 - 7
                        const lw = 7

                        // Background track
                        ctx.beginPath()
                        ctx.arc(cx, cy, r, 0, Math.PI * 2)
                        ctx.strokeStyle = root.rgbaCss(Pywal.outlineVariant, 0.25)
                        ctx.lineWidth = lw
                        ctx.lineCap = "round"
                        ctx.stroke()

                        // Progress arc
                        const clamped = Math.max(0, Math.min(1, gauge.animRatio))
                        if (clamped > 0.005) {
                            const start = -Math.PI / 2
                            const end = start + clamped * Math.PI * 2
                            ctx.beginPath()
                            ctx.arc(cx, cy, r, start, end)
                            ctx.strokeStyle = root.rgbaCss(gauge.accent, 1.0)
                            ctx.lineWidth = lw
                            ctx.lineCap = "round"
                            ctx.stroke()
                        }
                    }
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 0

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: gauge.valueText
                        font.pixelSize: 16
                        font.weight: Font.Bold
                        color: Pywal.foreground
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: gauge.title
                        font.pixelSize: 9
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.6
                        color: Qt.alpha(Pywal.foreground, 0.6)
                    }
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                Layout.maximumWidth: gauge.width - 14
                text: gauge.subText
                font.pixelSize: 11
                color: Qt.alpha(Pywal.foreground, 0.72)
                elide: Text.ElideRight
            }
        }
    }

    // Inline multi-series live sparkline graph
    component TelemetryGraph: Canvas {
        id: graph
        property var cpuData: []
        property var memData: []
        property var gpuData: []
        property bool showGpu: true
        property int maxPoints: 40

        antialiasing: true
        onCpuDataChanged: requestPaint()
        onMemDataChanged: requestPaint()
        onGpuDataChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()

        onPaint: {
            const ctx = getContext("2d")
            const w = width
            const h = height
            ctx.clearRect(0, 0, w, h)
            if (w <= 4 || h <= 4) return

            const padTop = 6
            const padBot = 6
            const plotH = h - padTop - padBot

            // Dashed percentage gridlines
            ctx.save()
            ctx.strokeStyle = root.rgbaCss(Pywal.outline, 0.18)
            ctx.lineWidth = 1
            ctx.setLineDash([3, 4])
            const levels = [0.25, 0.5, 0.75]
            for (let i = 0; i < levels.length; i++) {
                const y = padTop + plotH * (1 - levels[i])
                ctx.beginPath()
                ctx.moveTo(0, y)
                ctx.lineTo(w, y)
                ctx.stroke()
            }
            ctx.restore()

            function drawSeries(arr, color, fillAlpha) {
                if (!arr || arr.length < 2) return
                const step = w / Math.max(1, graph.maxPoints - 1)
                const startIdx = Math.max(0, graph.maxPoints - arr.length)
                const pts = []
                for (let i = 0; i < arr.length; i++) {
                    const v = Math.max(0, Math.min(1, Number(arr[i]) || 0))
                    pts.push({
                        x: (startIdx + i) * step,
                        y: padTop + plotH * (1 - v)
                    })
                }

                // Gradient fill under line
                ctx.beginPath()
                ctx.moveTo(pts[0].x, h - padBot)
                for (let i = 0; i < pts.length; i++) {
                    ctx.lineTo(pts[i].x, pts[i].y)
                }
                ctx.lineTo(pts[pts.length - 1].x, h - padBot)
                ctx.closePath()
                const grad = ctx.createLinearGradient(0, padTop, 0, h - padBot)
                grad.addColorStop(0, root.rgbaCss(color, fillAlpha))
                grad.addColorStop(1, root.rgbaCss(color, 0.01))
                ctx.fillStyle = grad
                ctx.fill()

                // Crisp stroke
                ctx.beginPath()
                ctx.moveTo(pts[0].x, pts[0].y)
                for (let i = 1; i < pts.length; i++) {
                    ctx.lineTo(pts[i].x, pts[i].y)
                }
                ctx.strokeStyle = root.rgbaCss(color, 0.95)
                ctx.lineWidth = 2
                ctx.lineJoin = "round"
                ctx.lineCap = "round"
                ctx.stroke()

                // Active endpoint dot
                const last = pts[pts.length - 1]
                ctx.beginPath()
                ctx.arc(last.x, last.y, 3, 0, Math.PI * 2)
                ctx.fillStyle = root.rgbaCss(color, 1.0)
                ctx.fill()
            }

            drawSeries(graph.memData, Pywal.secondary, 0.14)
            if (graph.showGpu) drawSeries(graph.gpuData, Pywal.tertiary, 0.12)
            drawSeries(graph.cpuData, Pywal.primary, 0.20)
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

    Item {
        anchors.fill: parent
        focus: root.shouldShow
        Keys.onEscapePressed: root.closeMenu()
    }

    // Main frosted-glass About modal
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(820, root.width - 48)
        height: Math.min(contentCol.implicitHeight + 44, root.height - 56)
        radius: 22
        color: Qt.alpha(Pywal.surfaceContainerHighest, 0.85)
        border.width: 1
        border.color: Qt.alpha(Pywal.outlineVariant, 0.5)
        clip: true

        opacity: root.shouldShow ? 1.0 : 0.0
        scale: root.shouldShow ? 1.0 : 0.95

        Behavior on opacity {
            NumberAnimation { duration: Material3Anim.short4; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation { duration: Material3Anim.medium1; easing.type: Easing.OutBack; easing.overshoot: 1.04 }
        }

        MouseArea { anchors.fill: parent }

        Flickable {
            id: scroller
            anchors.fill: parent
            anchors.margins: 22
            contentWidth: width
            contentHeight: contentCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ScrollBar.vertical: ScrollBar {
                policy: scroller.contentHeight > scroller.height ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
            }

            ColumnLayout {
                id: contentCol
                width: scroller.width
                spacing: 14

                // === HEADER ===
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 14

                    Rectangle {
                        width: 48
                        height: 48
                        radius: 14
                        color: Qt.alpha(Pywal.primary, 0.16)
                        border.width: 1
                        border.color: Qt.alpha(Pywal.primary, 0.3)

                        Text {
                            anchors.centerIn: parent
                            text: "󱄅"
                            font.family: "Material Design Icons"
                            font.pixelSize: 28
                            color: Pywal.primary
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        RowLayout {
                            spacing: 8
                            Text {
                                text: root.osPrettyName
                                font.pixelSize: 19
                                font.weight: Font.Bold
                                color: Pywal.foreground
                            }

                            Rectangle {
                                implicitWidth: niwaTxt.implicitWidth + 12
                                implicitHeight: 20
                                radius: 6
                                color: Qt.alpha(Pywal.secondary, 0.16)
                                border.width: 1
                                border.color: Qt.alpha(Pywal.secondary, 0.3)

                                Text {
                                    id: niwaTxt
                                    anchors.centerIn: parent
                                    text: "Niwa Desktop v0.3"
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                    color: Pywal.secondary
                                }
                            }

                            Rectangle {
                                visible: root.nixGeneration.length > 0
                                implicitWidth: genTxt.implicitWidth + 12
                                implicitHeight: 20
                                radius: 6
                                color: Qt.alpha(Pywal.primary, 0.16)
                                border.width: 1
                                border.color: Qt.alpha(Pywal.primary, 0.3)

                                Text {
                                    id: genTxt
                                    anchors.centerIn: parent
                                    text: `Gen ${root.nixGeneration}`
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                    color: Pywal.primary
                                }
                            }
                        }

                        Text {
                            text: `${root.hostName}  •  ${root.archName}${root.uptimeText !== "..." ? `  •  ${root.uptimeText}` : ""}`
                            font.pixelSize: 12
                            color: Qt.alpha(Pywal.foreground, 0.68)
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    // Action buttons
                    RowLayout {
                        spacing: 6

                        Rectangle {
                            width: copyRow.implicitWidth + 20
                            height: 32
                            radius: 10
                            color: copyMouse.containsMouse ? Qt.alpha(Pywal.primary, 0.25) : Qt.alpha(Pywal.primary, 0.15)
                            border.width: 1
                            border.color: Qt.alpha(Pywal.primary, 0.38)

                            RowLayout {
                                id: copyRow
                                anchors.centerIn: parent
                                spacing: 5
                                Text {
                                    text: root.copiedInfo ? "󰄬" : "󰅌"
                                    font.family: "Material Design Icons"
                                    font.pixelSize: 14
                                    color: Pywal.primary
                                }
                                Text {
                                    text: root.copiedInfo ? "Copied" : "Copy"
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                    color: Pywal.primary
                                }
                            }

                            MouseArea {
                                id: copyMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.copyInfo()
                            }
                        }

                        Rectangle {
                            width: 32
                            height: 32
                            radius: 10
                            color: refreshMouse.containsMouse ? Qt.alpha(Pywal.surfaceContainerHigh, 0.95) : Qt.alpha(Pywal.surfaceContainerHigh, 0.6)
                            border.width: 1
                            border.color: Qt.alpha(Pywal.outlineVariant, 0.35)

                            Text {
                                anchors.centerIn: parent
                                text: "󰑐"
                                font.family: "Material Design Icons"
                                font.pixelSize: 16
                                color: Pywal.foreground
                                rotation: root.refreshing ? 180 : 0
                                Behavior on rotation { NumberAnimation { duration: 300 } }
                            }

                            MouseArea {
                                id: refreshMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.refreshAll()
                            }
                        }

                        Rectangle {
                            width: 32
                            height: 32
                            radius: 10
                            color: settingsMouse.containsMouse ? Qt.alpha(Pywal.surfaceContainerHigh, 0.95) : Qt.alpha(Pywal.surfaceContainerHigh, 0.6)
                            border.width: 1
                            border.color: Qt.alpha(Pywal.outlineVariant, 0.35)

                            Text {
                                anchors.centerIn: parent
                                text: "󰒓"
                                font.family: "Material Design Icons"
                                font.pixelSize: 16
                                color: Pywal.foreground
                            }

                            MouseArea {
                                id: settingsMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.closeMenu()
                                    Quickshell.execDetached(["quickshell", "ipc", "call", "settings", "openSection", "system"])
                                }
                            }
                        }

                        Rectangle {
                            width: 32
                            height: 32
                            radius: 10
                            color: closeMouse.containsMouse ? Qt.alpha(Pywal.error, 0.25) : Qt.alpha(Pywal.surfaceContainerHigh, 0.6)
                            border.width: 1
                            border.color: closeMouse.containsMouse ? Qt.alpha(Pywal.error, 0.45) : Qt.alpha(Pywal.outlineVariant, 0.35)

                            Text {
                                anchors.centerIn: parent
                                text: "󰅖"
                                font.family: "Material Design Icons"
                                font.pixelSize: 16
                                color: closeMouse.containsMouse ? Pywal.error : Pywal.foreground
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

                // === LIVE DONUT GAUGES ===
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    DonutGauge {
                        title: "CPU"
                        ratio: root.cpuPerc
                        valueText: `${Math.round(root.cpuPerc * 100)}%`
                        accent: root.usageColor(root.cpuPerc, Pywal.primary)
                        subText: {
                            const parts = []
                            if (root.cpuTempC > 0) parts.push(`${Math.round(root.cpuTempC)}°C`)
                            if (root.cpuLogicalCores > 0) parts.push(`${root.cpuPhysicalCores}C/${root.cpuLogicalCores}T`)
                            return parts.length > 0 ? parts.join(" · ") : "Processor"
                        }
                    }

                    DonutGauge {
                        title: "RAM"
                        ratio: root.memPerc
                        valueText: `${Math.round(root.memPerc * 100)}%`
                        accent: root.usageColor(root.memPerc, Pywal.secondary)
                        subText: `${root.formatBytes(root.memUsedBytes)} / ${root.formatBytes(root.memTotalBytes)}`
                    }

                    DonutGauge {
                        title: "GPU"
                        visible: root.hasGpuMetrics
                        ratio: root.gpuPerc
                        valueText: `${Math.round(root.gpuPerc * 100)}%`
                        accent: root.usageColor(root.gpuPerc, Pywal.tertiary)
                        subText: {
                            const parts = []
                            if (root.gpuTempC > 0) parts.push(`${Math.round(root.gpuTempC)}°C`)
                            if (root.gpuVramTotalBytes > 0) parts.push(root.formatBytes(root.gpuVramUsedBytes))
                            return parts.length > 0 ? parts.join(" · ") : "Graphics"
                        }
                    }

                    DonutGauge {
                        title: "STORAGE"
                        ratio: root.totalDiskPct
                        valueText: `${Math.round(root.totalDiskPct * 100)}%`
                        accent: root.usageColor(root.totalDiskPct, Pywal.info)
                        subText: `${root.formatBytes(root.totalDiskUsed)} / ${root.formatBytes(root.totalDiskSize)}`
                    }
                }

                // === TWO-COLUMN BODY ===
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    // --- LEFT COLUMN: Live graph + Storage ---
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1.18
                        Layout.alignment: Qt.AlignTop
                        spacing: 12

                        // Live Activity Graph Card
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: graphCol.implicitHeight + 24
                            radius: 16
                            color: Qt.alpha(Pywal.surfaceContainerHigh, 0.48)
                            border.width: 1
                            border.color: Qt.alpha(Pywal.outlineVariant, 0.28)

                            ColumnLayout {
                                id: graphCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 12
                                spacing: 8

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        text: "󰄨"
                                        font.family: "Material Design Icons"
                                        font.pixelSize: 15
                                        color: Pywal.primary
                                    }

                                    Text {
                                        text: "Live Activity"
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                        color: Pywal.foreground
                                    }

                                    Item { Layout.fillWidth: true }

                                    Text {
                                        visible: root.loadAvgText.length > 0
                                        text: `Load ${root.loadAvgText}`
                                        font.pixelSize: 10
                                        color: Qt.alpha(Pywal.foreground, 0.58)
                                    }
                                }

                                // Graph container with Y-axis labels
                                Item {
                                    Layout.fillWidth: true
                                    height: 88

                                    TelemetryGraph {
                                        anchors.fill: parent
                                        anchors.rightMargin: 32
                                        cpuData: root.cpuHistory
                                        memData: root.memHistory
                                        gpuData: root.gpuHistory
                                        showGpu: root.hasGpuMetrics
                                        maxPoints: root.maxHistory
                                    }

                                    ColumnLayout {
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        anchors.topMargin: 1
                                        anchors.bottomMargin: 1
                                        width: 28

                                        Text { text: "100%"; font.pixelSize: 9; color: Qt.alpha(Pywal.foreground, 0.45); Layout.alignment: Qt.AlignRight }
                                        Item { Layout.fillHeight: true }
                                        Text { text: "50%"; font.pixelSize: 9; color: Qt.alpha(Pywal.foreground, 0.45); Layout.alignment: Qt.AlignRight }
                                        Item { Layout.fillHeight: true }
                                        Text { text: "0%"; font.pixelSize: 9; color: Qt.alpha(Pywal.foreground, 0.45); Layout.alignment: Qt.AlignRight }
                                    }
                                }

                                // Legend + Network speed footer
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10

                                    RowLayout {
                                        spacing: 4
                                        Rectangle { width: 8; height: 8; radius: 4; color: Pywal.primary }
                                        Text {
                                            text: `CPU ${Math.round(root.cpuPerc * 100)}%`
                                            font.pixelSize: 10
                                            color: Qt.alpha(Pywal.foreground, 0.78)
                                        }
                                    }

                                    RowLayout {
                                        spacing: 4
                                        Rectangle { width: 8; height: 8; radius: 4; color: Pywal.secondary }
                                        Text {
                                            text: `RAM ${Math.round(root.memPerc * 100)}%`
                                            font.pixelSize: 10
                                            color: Qt.alpha(Pywal.foreground, 0.78)
                                        }
                                    }

                                    RowLayout {
                                        visible: root.hasGpuMetrics
                                        spacing: 4
                                        Rectangle { width: 8; height: 8; radius: 4; color: Pywal.tertiary }
                                        Text {
                                            text: `GPU ${Math.round(root.gpuPerc * 100)}%`
                                            font.pixelSize: 10
                                            color: Qt.alpha(Pywal.foreground, 0.78)
                                        }
                                    }

                                    Item { Layout.fillWidth: true }

                                    Text {
                                        text: `󰜮 ${root.formatSpeed(root.netDownBps)}  󰜷 ${root.formatSpeed(root.netUpBps)}`
                                        font.family: "Material Design Icons"
                                        font.pixelSize: 10
                                        color: Qt.alpha(Pywal.foreground, 0.65)
                                    }
                                }

                                // Swap & VRAM mini bars
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10
                                    visible: root.swapTotalBytes > 0 || root.gpuVramTotalBytes > 0

                                    ColumnLayout {
                                        visible: root.swapTotalBytes > 0
                                        Layout.fillWidth: true
                                        spacing: 3

                                        RowLayout {
                                            Layout.fillWidth: true
                                            Text { text: "Swap"; font.pixelSize: 10; color: Qt.alpha(Pywal.foreground, 0.62) }
                                            Item { Layout.fillWidth: true }
                                            Text {
                                                text: `${root.formatBytes(root.swapUsedBytes)} / ${root.formatBytes(root.swapTotalBytes)}`
                                                font.pixelSize: 10
                                                color: Qt.alpha(Pywal.foreground, 0.72)
                                            }
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            height: 5
                                            radius: 3
                                            color: Qt.alpha(Pywal.outlineVariant, 0.25)
                                            Rectangle {
                                                width: parent.width * root.swapPerc
                                                height: parent.height
                                                radius: 3
                                                color: root.usageColor(root.swapPerc, Pywal.secondary)
                                                Behavior on width { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
                                            }
                                        }
                                    }

                                    ColumnLayout {
                                        visible: root.gpuVramTotalBytes > 0
                                        Layout.fillWidth: true
                                        spacing: 3

                                        RowLayout {
                                            Layout.fillWidth: true
                                            Text {
                                                text: root.gpuJunctionTempC > 0 ? `VRAM · ${Math.round(root.gpuJunctionTempC)}°C junc` : "VRAM"
                                                font.pixelSize: 10
                                                color: Qt.alpha(Pywal.foreground, 0.62)
                                            }
                                            Item { Layout.fillWidth: true }
                                            Text {
                                                text: `${root.formatBytes(root.gpuVramUsedBytes)} / ${root.formatBytes(root.gpuVramTotalBytes)}`
                                                font.pixelSize: 10
                                                color: Qt.alpha(Pywal.foreground, 0.72)
                                            }
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            height: 5
                                            radius: 3
                                            color: Qt.alpha(Pywal.outlineVariant, 0.25)
                                            Rectangle {
                                                width: parent.width * root.gpuVramPerc
                                                height: parent.height
                                                radius: 3
                                                color: root.usageColor(root.gpuVramPerc, Pywal.tertiary)
                                                Behavior on width { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Storage & Disks Card
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: storageCol.implicitHeight + 24
                            radius: 16
                            color: Qt.alpha(Pywal.surfaceContainerHigh, 0.48)
                            border.width: 1
                            border.color: Qt.alpha(Pywal.outlineVariant, 0.28)

                            ColumnLayout {
                                id: storageCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 12
                                spacing: 10

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        text: "󰋊"
                                        font.family: "Material Design Icons"
                                        font.pixelSize: 15
                                        color: Pywal.info
                                    }

                                    Text {
                                        text: "Storage & Disks"
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                        color: Pywal.foreground
                                    }

                                    Item { Layout.fillWidth: true }

                                    Text {
                                        visible: root.nvmeTempC > 0
                                        text: `NVMe ${Math.round(root.nvmeTempC)}°C`
                                        font.pixelSize: 10
                                        color: Qt.alpha(Pywal.foreground, 0.62)
                                    }

                                    Text {
                                        text: `${root.formatBytes(root.totalDiskAvail)} free`
                                        font.pixelSize: 10
                                        font.weight: Font.Medium
                                        color: Pywal.success
                                    }
                                }

                                // Segmented total-usage stacked bar
                                Rectangle {
                                    visible: root.diskMounts.length > 0 && root.totalDiskSize > 0
                                    Layout.fillWidth: true
                                    height: 10
                                    radius: 5
                                    color: Qt.alpha(Pywal.outlineVariant, 0.22)
                                    clip: true

                                    Row {
                                        anchors.fill: parent
                                        spacing: 2

                                        Repeater {
                                            model: root.diskMounts
                                            Rectangle {
                                                required property var modelData
                                                required property int index
                                                width: Math.max(4, (parent.width - Math.max(0, root.diskMounts.length - 1) * 2) * (modelData.used / root.totalDiskSize))
                                                height: parent.height
                                                color: root.diskSegmentColor(index)
                                            }
                                        }
                                    }
                                }

                                // Per-partition rows with clickable open-in-Thunar
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Repeater {
                                        model: root.diskMounts

                                        Rectangle {
                                            id: diskRow
                                            required property var modelData
                                            required property int index
                                            readonly property color barAccent: root.usageColor(modelData.pct, root.diskSegmentColor(index))

                                            Layout.fillWidth: true
                                            implicitHeight: diskInner.implicitHeight + 14
                                            radius: 10
                                            color: diskMouse.containsMouse
                                                ? Qt.alpha(Pywal.surfaceContainerHighest, 0.72)
                                                : Qt.alpha(Pywal.surfaceContainerLow, 0.45)
                                            border.width: 1
                                            border.color: diskMouse.containsMouse
                                                ? Qt.alpha(barAccent, 0.42)
                                                : Qt.alpha(Pywal.outlineVariant, 0.18)

                                            ColumnLayout {
                                                id: diskInner
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.verticalCenter: parent.verticalCenter
                                                anchors.margins: 9
                                                spacing: 5

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 6

                                                    Rectangle {
                                                        width: 7
                                                        height: 7
                                                        radius: 4
                                                        color: root.diskSegmentColor(diskRow.index)
                                                    }

                                                    Text {
                                                        text: root.shortMount(diskRow.modelData.mount)
                                                        font.pixelSize: 12
                                                        font.weight: Font.DemiBold
                                                        color: Pywal.foreground
                                                        elide: Text.ElideMiddle
                                                        Layout.maximumWidth: 160
                                                    }

                                                    Rectangle {
                                                        implicitWidth: fsLbl.implicitWidth + 8
                                                        implicitHeight: 16
                                                        radius: 4
                                                        color: Qt.alpha(Pywal.outlineVariant, 0.2)
                                                        Text {
                                                            id: fsLbl
                                                            anchors.centerIn: parent
                                                            text: diskRow.modelData.fstype
                                                            font.pixelSize: 9
                                                            color: Qt.alpha(Pywal.foreground, 0.7)
                                                        }
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: diskRow.modelData.source.replace(/^\/dev\//, "")
                                                        font.pixelSize: 10
                                                        color: Qt.alpha(Pywal.foreground, 0.48)
                                                        elide: Text.ElideRight
                                                    }

                                                    Rectangle {
                                                        implicitWidth: pctLbl.implicitWidth + 10
                                                        implicitHeight: 18
                                                        radius: 5
                                                        color: Qt.alpha(diskRow.barAccent, 0.18)

                                                        Text {
                                                            id: pctLbl
                                                            anchors.centerIn: parent
                                                            text: `${diskRow.modelData.pctInt}%`
                                                            font.pixelSize: 10
                                                            font.weight: Font.Bold
                                                            color: diskRow.barAccent
                                                        }
                                                    }
                                                }

                                                Rectangle {
                                                    Layout.fillWidth: true
                                                    height: 6
                                                    radius: 3
                                                    color: Qt.alpha(Pywal.outlineVariant, 0.22)

                                                    Rectangle {
                                                        width: parent.width * diskRow.modelData.pct
                                                        height: parent.height
                                                        radius: 3
                                                        color: diskRow.barAccent
                                                        Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
                                                    }
                                                }

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    Text {
                                                        text: `${root.formatBytes(diskRow.modelData.used)} / ${root.formatBytes(diskRow.modelData.size)}`
                                                        font.pixelSize: 10
                                                        color: Qt.alpha(Pywal.foreground, 0.68)
                                                    }
                                                    Item { Layout.fillWidth: true }
                                                    Text {
                                                        text: `${root.formatBytes(diskRow.modelData.avail)} free`
                                                        font.pixelSize: 10
                                                        color: Qt.alpha(Pywal.foreground, 0.56)
                                                    }
                                                }
                                            }

                                            MouseArea {
                                                id: diskMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    root.closeMenu()
                                                    Quickshell.execDetached(["thunar", diskRow.modelData.mount])
                                                }
                                            }
                                        }
                                    }
                                }

                                // Physical drives chips
                                Flow {
                                    visible: root.physicalDisks.length > 0
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Repeater {
                                        model: root.physicalDisks
                                        Rectangle {
                                            required property var modelData
                                            implicitWidth: drvRow.implicitWidth + 14
                                            implicitHeight: 22
                                            radius: 6
                                            color: Qt.alpha(Pywal.surfaceContainerLow, 0.5)
                                            border.width: 1
                                            border.color: Qt.alpha(Pywal.outlineVariant, 0.22)

                                            RowLayout {
                                                id: drvRow
                                                anchors.centerIn: parent
                                                spacing: 5
                                                Text {
                                                    text: modelData.tran || "DISK"
                                                    font.pixelSize: 8
                                                    font.weight: Font.Bold
                                                    color: Pywal.info
                                                }
                                                Text {
                                                    text: `${modelData.model} · ${root.formatBytes(modelData.size)}`
                                                    font.pixelSize: 9
                                                    color: Qt.alpha(Pywal.foreground, 0.72)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // --- RIGHT COLUMN: Hardware + Software + Palette ---
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1.0
                        Layout.alignment: Qt.AlignTop
                        spacing: 12

                        // Hardware Card
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: hwCol.implicitHeight + 24
                            radius: 16
                            color: Qt.alpha(Pywal.surfaceContainerHigh, 0.48)
                            border.width: 1
                            border.color: Qt.alpha(Pywal.outlineVariant, 0.28)

                            ColumnLayout {
                                id: hwCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 12
                                spacing: 8

                                RowLayout {
                                    spacing: 7
                                    Text { text: "󰍛"; font.family: "Material Design Icons"; font.pixelSize: 15; color: Pywal.primary }
                                    Text { text: "Hardware"; font.pixelSize: 13; font.weight: Font.DemiBold; color: Pywal.foreground }
                                }

                                Repeater {
                                    model: {
                                        const rows = [
                                            {
                                                icon: "󰍛",
                                                label: "CPU",
                                                value: `${root.cpuModel}${root.cpuMaxFreq ? ` @ ${root.cpuMaxFreq}` : ""}`
                                            },
                                            {
                                                icon: "󰢮",
                                                label: "GPU",
                                                value: `${root.gpuModel || "Unknown"}${root.gpuDriver ? ` (${root.gpuDriver})` : ""}`
                                            }
                                        ]
                                        for (let i = 0; i < root.displays.length; i++) {
                                            const d = root.displays[i]
                                            rows.push({
                                                icon: "󰖯",
                                                label: d.label,
                                                value: d.detail
                                            })
                                        }
                                        return rows
                                    }

                                    RowLayout {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Text {
                                            text: modelData.icon
                                            font.family: "Material Design Icons"
                                            font.pixelSize: 13
                                            color: Pywal.primary
                                            Layout.preferredWidth: 16
                                        }
                                        Text {
                                            text: modelData.label
                                            font.pixelSize: 11
                                            font.weight: Font.Medium
                                            color: Qt.alpha(Pywal.foreground, 0.62)
                                            Layout.preferredWidth: 90
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.value
                                            font.pixelSize: 11
                                            color: Pywal.foreground
                                            elide: Text.ElideRight
                                        }
                                    }
                                }
                            }
                        }

                        // Software & Environment Card
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: swCol.implicitHeight + 24
                            radius: 16
                            color: Qt.alpha(Pywal.surfaceContainerHigh, 0.48)
                            border.width: 1
                            border.color: Qt.alpha(Pywal.outlineVariant, 0.28)

                            ColumnLayout {
                                id: swCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 12
                                spacing: 7

                                RowLayout {
                                    spacing: 7
                                    Text { text: "󰌽"; font.family: "Material Design Icons"; font.pixelSize: 15; color: Pywal.secondary }
                                    Text { text: "Software & Desktop"; font.pixelSize: 13; font.weight: Font.DemiBold; color: Pywal.foreground }
                                }

                                Repeater {
                                    model: [
                                        { icon: "󰌽", label: "Kernel", value: root.kernelVersion },
                                        { icon: "󰖯", label: "Compositor", value: root.hyprVersion ? `Hyprland ${root.hyprVersion} (Wayland)` : "Hyprland (Wayland)" },
                                        { icon: "󰆍", label: "Shell", value: root.qsVersion || "QuickShell" },
                                        { icon: "󰏗", label: "Packages", value: root.packagesText || "..." },
                                        { icon: "󰉼", label: "Theme", value: root.themeText || "..." },
                                        { icon: "󰉼", label: "Icons", value: root.iconsText || "..." },
                                        { icon: "󰛖", label: "Font", value: root.fontText || "..." },
                                        { icon: "󰇀", label: "Cursor", value: root.cursorText || "..." },
                                        { icon: "󰈀", label: "Local IP", value: root.localIpText || "..." },
                                        { icon: "󰗊", label: "Locale", value: root.localeText || "..." }
                                    ]

                                    RowLayout {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Text {
                                            text: modelData.icon
                                            font.family: "Material Design Icons"
                                            font.pixelSize: 13
                                            color: Pywal.secondary
                                            Layout.preferredWidth: 16
                                        }
                                        Text {
                                            text: modelData.label
                                            font.pixelSize: 11
                                            font.weight: Font.Medium
                                            color: Qt.alpha(Pywal.foreground, 0.62)
                                            Layout.preferredWidth: 74
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.value
                                            font.pixelSize: 11
                                            color: Pywal.foreground
                                            elide: Text.ElideRight
                                        }
                                    }
                                }
                            }
                        }

                        // Theme Color Palette Strip
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: palCol.implicitHeight + 20
                            radius: 16
                            color: Qt.alpha(Pywal.surfaceContainerHigh, 0.48)
                            border.width: 1
                            border.color: Qt.alpha(Pywal.outlineVariant, 0.28)

                            ColumnLayout {
                                id: palCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.margins: 12
                                spacing: 6

                                Text {
                                    text: "Active Palette"
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    color: Qt.alpha(Pywal.foreground, 0.65)
                                }

                                GridLayout {
                                    Layout.fillWidth: true
                                    columns: 8
                                    columnSpacing: 6
                                    rowSpacing: 6

                                    Repeater {
                                        model: [
                                            Pywal.color0, Pywal.color1, Pywal.color2, Pywal.color3,
                                            Pywal.color4, Pywal.color5, Pywal.color6, Pywal.color7,
                                            Pywal.color8, Pywal.color9, Pywal.color10, Pywal.color11,
                                            Pywal.color12, Pywal.color13, Pywal.color14, Pywal.color15
                                        ]

                                        Rectangle {
                                            required property color modelData
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 16
                                            radius: 5
                                            color: modelData
                                            border.width: 1
                                            border.color: Qt.alpha(Pywal.outlineVariant, 0.25)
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
}
