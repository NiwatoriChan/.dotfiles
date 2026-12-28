pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "." as QsServices

Singleton {
    id: root

    readonly property list<AccessPoint> networks: []
    readonly property AccessPoint active: networks.find(n => n.active) ?? null
    property bool wifiEnabled: true
    readonly property bool scanning: rescanProc.running
    
    // Ethernet adapter properties
    property bool _hasEthernet: false
    property bool _ethernetPlugged: false
    property bool _ethernetConnected: false
    property bool _ethernetSharingActive: false
    property string _ethernetDevice: ""
    property string _ethernetConnection: ""
    property bool _hasWifiDevice: true

    readonly property bool hasEthernet: _hasEthernet
    readonly property bool ethernetPlugged: _ethernetPlugged
    readonly property bool ethernetConnected: _ethernetConnected
    readonly property bool ethernetSharingActive: _ethernetSharingActive
    readonly property string ethernetDevice: _ethernetDevice
    readonly property string ethernetConnection: _ethernetConnection
    readonly property bool hasWifiDevice: _hasWifiDevice

    // Host capability: true only on hosts importing modules/ethernet-sharing.nix,
    // which writes ~/.config/quickshell-host.json via home-manager.
    property bool _ethernetSharingAvailable: false
    readonly property bool ethernetSharingAvailable: _ethernetSharingAvailable

    FileView {
        id: hostFeaturesFile
        path: {
            const home = Quickshell.env("HOME")
            const xdg = Quickshell.env("XDG_CONFIG_HOME")
            const cfgHome = (xdg && xdg.length > 0) ? xdg : `${home}/.config`
            return `${cfgHome}/quickshell-host.json`
        }
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root._ethernetSharingAvailable = JSON.parse(text())?.ethernetSharing === true
            } catch (e) {
                root._ethernetSharingAvailable = false
            }
        }
        onLoadFailed: root._ethernetSharingAvailable = false
    }

    // Convenience properties for UI
    readonly property bool wifiConnected: active !== null
    readonly property bool connected: wifiConnected || ethernetConnected
    readonly property string ssid: active?.ssid ?? (ethernetConnected ? (_ethernetConnection || "Ethernet") : "Not Connected")
    readonly property int signalStrength: active?.strength ?? 0
    
    property var savedNetworks: []
    
    // Consumer visibility control - set to false to pause polling when UI is hidden
    property bool pollingActive: true

    function enableWifi(enabled: bool): void {
        const cmd = enabled ? "on" : "off";
        enableWifiProc.exec(["nmcli", "radio", "wifi", cmd]);
    }

    function toggleWifi(): void {
        const cmd = wifiEnabled ? "off" : "on";
        enableWifiProc.exec(["nmcli", "radio", "wifi", cmd]);
    }

    function toggleEthernetSharing(): void {
        if (_ethernetSharingActive) {
            stopEthernetSharing();
        } else {
            startEthernetSharing();
        }
    }

    function startEthernetSharing(): void {
        QsServices.Logger.info("Network", "Starting Ethernet sharing...");
        if (!savedNetworks.includes("Ethernet Sharing")) {
            createAndStartSharingProc.running = true;
        } else {
            startSharingProc.running = true;
        }
    }

    function stopEthernetSharing(): void {
        QsServices.Logger.info("Network", "Stopping Ethernet sharing...");
        stopSharingProc.running = true;
    }

    function rescanWifi(): void {
        rescanProc.running = true;
    }

    function refreshDevices(): void {
        getDevices.running = true;
    }

    function connectToNetwork(ssid: string, password: string): void {
        // Validate SSID to prevent command injection
        if (!ssid || ssid.trim().length === 0) {
            QsServices.Logger.warn("Network", "Invalid SSID: empty")
            return
        }
        
        // Check for dangerous characters that could be used for injection
        const dangerousChars = [";", "`", "$", "|", "&", "\n", "\r", "\\"]
        for (let i = 0; i < dangerousChars.length; i++) {
            if (ssid.includes(dangerousChars[i])) {
                QsServices.Logger.warn("Network", "Invalid SSID: contains dangerous character")
                return
            }
        }
        
        QsServices.Logger.info("Network", `Connecting to: ${ssid} ${password.length > 0 ? "(with password)" : "(saved)"}`)
        
        if (password && password.length > 0) {
            // Connect to new network with password
            connectProc.exec(["nmcli", "dev", "wifi", "connect", ssid, "password", password]);
        } else {
            // Connect to saved network using connection name (which is usually the SSID)
            connectProc.exec(["nmcli", "connection", "up", "id", ssid]);
        }
    }

    function refreshSavedNetworks(): void {
        checkSavedProc.running = true;
    }
    
    function isNetworkSaved(ssid: string): bool {
        return savedNetworks.includes(ssid);
    }

    function disconnectFromNetwork(): void {
        if (active) {
            disconnectProc.exec(["nmcli", "connection", "down", active.ssid]);
        }
    }

    function getWifiStatus(): void {
        wifiStatusProc.running = true;
    }

    Process {
        running: true
        command: ["nmcli", "m"]
        stdout: SplitParser {
            onRead: {
                getNetworks.running = true;
                getDevices.running = true;
            }
        }
    }

    Process {
        id: wifiStatusProc

        running: true
        command: ["nmcli", "radio", "wifi"]
        environment: ({
                LANG: "C.UTF-8",
                LC_ALL: "C.UTF-8"
            })
        stdout: StdioCollector {
            onStreamFinished: {
                root.wifiEnabled = text.trim() === "enabled";
            }
        }
    }

    Process {
        id: enableWifiProc

        onExited: {
            root.getWifiStatus();
            getNetworks.running = true;
            getDevices.running = true;
        }
    }

    Process {
        id: rescanProc

        command: ["nmcli", "dev", "wifi", "list", "--rescan", "yes"]
        onExited: {
            getNetworks.running = true;
            getDevices.running = true;
        }
    }

    Process {
        id: connectProc

        stdout: SplitParser {
            onRead: data => {
                QsServices.Logger.debug("Network", `Connection output: ${data}`)
                getNetworks.running = true
                getDevices.running = true
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim().length > 0) {
                    QsServices.Logger.warn("Network", `Connection error: ${text.trim()}`)
                }
            }
        }
        onExited: (code, status) => {
            QsServices.Logger.debug("Network", `Connection exited code=${code} status=${status}`)
            getNetworks.running = true
            getDevices.running = true
        }
    }

    Process {
        id: disconnectProc

        stdout: SplitParser {
            onRead: {
                getNetworks.running = true;
                getDevices.running = true;
            }
        }
    }

    Process {
        id: getDevices

        running: true
        command: ["nmcli", "-g", "DEVICE,TYPE,STATE,CONNECTION", "d"]
        environment: ({
                LANG: "C.UTF-8",
                LC_ALL: "C.UTF-8"
            })
        stdout: StdioCollector {
            onStreamFinished: {
                let ethFound = false;
                let ethPlugged = false;
                let ethConnected = false;
                let ethSharing = false;
                let ethDev = "";
                let ethConn = "";
                let wifiFound = false;

                const lines = text.trim().split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i];
                    if (!line) continue;
                    const parts = line.split(":");
                    if (parts.length < 3) continue;
                    const dev = parts[0];
                    const type = parts[1];
                    const state = parts[2];
                    const conn = parts.slice(3).join(":");

                    // Filter out virtual/container interfaces
                    if ((type === "ethernet" || type === "wired") &&
                        !dev.startsWith("vmnet") && !dev.startsWith("veth") &&
                        !dev.startsWith("virbr") && !dev.startsWith("docker") && !dev.startsWith("br-")) {
                        ethFound = true;
                        // In NetworkManager, 'unavailable' means carrier lost / unplugged.
                        // 'unmanaged' means NM is not managing it.
                        const isPlugged = state !== "unavailable" && state !== "unmanaged" && state !== "";
                        if (isPlugged) {
                            ethPlugged = true;
                            ethDev = dev;
                            ethConn = conn || dev;
                            if (state.startsWith("connected")) {
                                ethConnected = true;
                                if (conn === "Ethernet Sharing" || conn.toLowerCase().includes("share")) {
                                    ethSharing = true;
                                }
                            }
                        } else if (!ethDev) {
                            ethDev = dev;
                        }
                    } else if (type === "wifi") {
                        wifiFound = true;
                    }
                }

                root._hasEthernet = ethFound;
                root._ethernetPlugged = ethPlugged;
                root._ethernetConnected = ethConnected;
                root._ethernetSharingActive = ethSharing;
                root._ethernetDevice = ethDev;
                root._ethernetConnection = ethConn;
                root._hasWifiDevice = wifiFound;
            }
        }
    }
    
    Process {
        id: checkSavedProc
        
        command: ["nmcli", "-g", "NAME,ACTIVE", "connection", "show"]
        environment: ({
                LANG: "C.UTF-8",
                LC_ALL: "C.UTF-8"
            })
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split('\n').filter(n => n.length > 0);
                const saved = [];
                let sharingActive = false;
                for (let i = 0; i < lines.length; i++) {
                    const parts = lines[i].split(":");
                    const name = parts[0];
                    const active = parts.length > 1 && parts[parts.length - 1] === "yes";
                    if (name) saved.push(name);
                    if (active && (name === "Ethernet Sharing" || name.toLowerCase().includes("share"))) {
                        sharingActive = true;
                    }
                }
                root.savedNetworks = saved;
                root._ethernetSharingActive = sharingActive;
                // Keep logs quiet during periodic refresh; only emit on actual changes.
                const current = root.savedNetworks
                const prev = root._prevSavedNetworks
                let changed = current.length !== prev.length
                if (!changed) {
                    for (let i = 0; i < current.length; i++) {
                        if (current[i] !== prev[i]) {
                            changed = true
                            break
                        }
                    }
                }
                if (changed) {
                    root._prevSavedNetworks = current.slice(0)
                    QsServices.Logger.debug("Network", `Saved networks: ${root.savedNetworks.length}`)
                }
            }
        }
    }

    Process {
        id: createAndStartSharingProc
        command: ["nmcli", "connection", "add", "type", "ethernet", "con-name", "Ethernet Sharing", "ifname", "*", "ipv4.method", "shared", "ipv6.method", "ignore", "autoconnect", "no"]
        onExited: (code, status) => {
            QsServices.Logger.info("Network", `Create Ethernet sharing exited code=${code}`)
            if (code === 0) {
                startSharingProc.running = true;
            } else {
                root.refreshDevices();
                root.refreshSavedNetworks();
            }
        }
    }

    Process {
        id: startSharingProc
        command: ["nmcli", "connection", "up", "Ethernet Sharing"]
        onExited: (code, status) => {
            QsServices.Logger.info("Network", `Start Ethernet sharing exited code=${code}`)
            root.refreshDevices();
            root.refreshSavedNetworks();
        }
    }

    Process {
        id: stopSharingProc
        command: ["nmcli", "connection", "down", "Ethernet Sharing"]
        onExited: (code, status) => {
            QsServices.Logger.info("Network", `Stop Ethernet sharing exited code=${code}`)
            root.refreshDevices();
            root.refreshSavedNetworks();
        }
    }

    property var _prevSavedNetworks: []
    
    Component.onCompleted: {
        refreshSavedNetworks();
        refreshDevices();
    }
    
    Timer {
        interval: 10000 // Update networks and devices every 10 seconds
        running: root.pollingActive  // Pause when no consumer is visible
        repeat: true
        onTriggered: {
            refreshSavedNetworks();
            refreshDevices();
        }
    }

    Process {
        id: getNetworks

        running: true
        command: ["nmcli", "-g", "ACTIVE,SIGNAL,FREQ,SSID,BSSID,SECURITY", "d", "w"]
        environment: ({
                LANG: "C.UTF-8",
                LC_ALL: "C.UTF-8"
            })
        stdout: StdioCollector {
            onStreamFinished: {
                const PLACEHOLDER = "STRINGWHICHHOPEFULLYWONTBEUSED";
                const rep = new RegExp("\\\\:", "g");
                const rep2 = new RegExp(PLACEHOLDER, "g");

                const allNetworks = text.trim().split("\n").map(n => {
                    const net = n.replace(rep, PLACEHOLDER).split(":");
                    return {
                        active: net[0] === "yes",
                        strength: parseInt(net[1]),
                        frequency: parseInt(net[2]),
                        ssid: net[3]?.replace(rep2, ":") ?? "",
                        bssid: net[4]?.replace(rep2, ":") ?? "",
                        security: net[5] ?? ""
                    };
                }).filter(n => n.ssid && n.ssid.length > 0);

                // Group networks by SSID and prioritize connected ones
                const networkMap = new Map();
                for (const network of allNetworks) {
                    const existing = networkMap.get(network.ssid);
                    if (!existing) {
                        networkMap.set(network.ssid, network);
                    } else {
                        // Prioritize active/connected networks
                        if (network.active && !existing.active) {
                            networkMap.set(network.ssid, network);
                        } else if (!network.active && !existing.active) {
                            // If both are inactive, keep the one with better signal
                            if (network.strength > existing.strength) {
                                networkMap.set(network.ssid, network);
                            }
                        }
                        // If existing is active and new is not, keep existing
                    }
                }

                const networks = Array.from(networkMap.values());

                const rNetworks = root.networks;

                const destroyed = rNetworks.filter(rn => !networks.find(n => n.frequency === rn.frequency && n.ssid === rn.ssid && n.bssid === rn.bssid));
                for (const network of destroyed)
                    rNetworks.splice(rNetworks.indexOf(network), 1).forEach(n => n.destroy());

                for (const network of networks) {
                    const match = rNetworks.find(n => n.frequency === network.frequency && n.ssid === network.ssid && n.bssid === network.bssid);
                    if (match) {
                        match.lastIpcObject = network;
                    } else {
                        rNetworks.push(apComp.createObject(root, {
                            lastIpcObject: network
                        }));
                    }
                }
            }
        }
    }

    component AccessPoint: QtObject {
        required property var lastIpcObject
        readonly property string ssid: lastIpcObject.ssid
        readonly property string bssid: lastIpcObject.bssid
        readonly property int strength: lastIpcObject.strength
        readonly property int frequency: lastIpcObject.frequency
        readonly property bool active: lastIpcObject.active
        readonly property string security: lastIpcObject.security
        readonly property bool isSecure: security.length > 0
    }

    Component {
        id: apComp

        AccessPoint {}
    }
}

