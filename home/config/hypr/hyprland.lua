-- ==============================================================================
-- Hyprland Lua Configuration File
-- Ported from MangoWM configuration
-- Save to ~/.config/hypr/hyprland.lua
-- ==============================================================================

------------------
---- MONITORS ----
------------------

local hostname = ""
local host_file = io.open("/etc/hostname", "r")
if host_file then
    hostname = host_file:read("*l") or ""
    host_file:close()
end

if hostname == "Jeff" then
    hl.monitor({
        output   = "HDMI-A-1",
        mode     = "2560x1440@59.95",
        position = "0x0",
        scale    = 1,
    })
elseif hostname == "PotatoMonster" or hostname == "PetitOeuf" then
    hl.monitor({
        output   = "eDP-1",
        mode     = "1920x1080@60",
        position = "0x0",
        scale    = 1,
    })
    hl.monitor({
        output   = "",
        mode     = "preferred",
        position = "auto",
        scale    = 1,
    })
elseif hostname == "PwPoulet" then
    -- Second screen (HDMI-A-1, LG Ultrawide) placed on top (no VRR, native 75Hz)
    hl.monitor({
        output   = "HDMI-A-1",
        mode     = "2560x1080@74.99",
        position = "0x0",
        scale    = 1,
        vrr      = 0,
    })
    -- Main screen (DP-1, LG QHD) placed below it at y=1080 with 144Hz & VRR
    hl.monitor({
        output   = "DP-1",
        mode     = "2560x1440@144",
        position = "0x1080",
        scale    = 1,
        vrr      = 1,
    })
    -- Fallback for any other display
    hl.monitor({
        output   = "",
        mode     = "preferred",
        position = "auto",
        scale    = 1,
    })
else
    hl.monitor({
        output   = "HDMI-A-1",
        mode     = "2560x1080@74.99",
        position = "0x0",
        scale    = 1,
        vrr      = 0,
    })
    hl.monitor({
        output   = "DP-1",
        mode     = "2560x1440@144",
        position = "0x1080",
        scale    = 1,
        vrr      = 1,
    })
    hl.monitor({
        output   = "",
        mode     = "preferred",
        position = "auto",
        scale    = 1,
    })
end

--------------------
---- WORKSPACES ----
--------------------

if hostname == "PwPoulet" or hostname == "" then
    -- Pin all main workspaces (1 to 10) exclusively to DP-1 (main screen) with scrolling layout
    for i = 1, 10 do
        hl.workspace_rule({
            workspace = tostring(i),
            monitor = "DP-1",
            layout = "scrolling",
            default = (i == 1),
        })
    end

    -- Pin dedicated workspace 11 to HDMI-A-1 (second screen) with scrolling layout
    hl.workspace_rule({
        workspace = "11",
        monitor = "HDMI-A-1",
        layout = "scrolling",
        default = true,
    })
end

-- Ensure all dynamic/fallback workspaces also explicitly use the scrolling layout
for i = 12, 20 do
    hl.workspace_rule({
        workspace = tostring(i),
        layout = "scrolling",
    })
end


---------------------
---- MY PROGRAMS ----
---------------------

local terminal    = "kitty -1"
local fileManager = "luciole"
local menu        = "quickshell ipc call launcher toggle"

-------------------
---- AUTOSTART ----
-------------------

hl.on("hyprland.start", function ()
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP")
    hl.exec_cmd("systemctl --user import-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP")
    hl.exec_cmd("systemctl --user restart xdg-desktop-portal-hyprland")
    hl.exec_cmd("systemctl --user restart xdg-desktop-portal")
    hl.exec_cmd("quickshell -n")  -- Waybar-style bar; -n prevents duplicate instances
    -- hl.exec_cmd("mako")     -- Handled natively by Quickshell NotificationServer
    hl.exec_cmd("awww-daemon")
    hl.exec_cmd("/home/niwatorichan/.dotfiles/home/config/scripts/wallpaper-picker.sh --restore")
    hl.exec_cmd("wlsunset -t 4000 -T 4000")
    hl.exec_cmd("hypridle")
    hl.exec_cmd("hyprctl setcursor breeze_cursors 24")
    if hostname == "PwPoulet" or hostname == "" then
        hl.exec_cmd("xrandr --output DP-1 --primary")
    end
end)

-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("XCURSOR_THEME", "breeze_cursors")

-- Only set Nvidia-specific variables on hosts with Nvidia hardware (Jeff, PotatoMonster).
-- On AMD hosts (PwPoulet), AQ_NO_MODIFIERS degrades DCC memory bandwidth, and LIBVA nvidia breaks VA-API.
if hostname == "Jeff" or hostname == "PotatoMonster" then
    hl.env("AQ_NO_MODIFIERS", "1")
    hl.env("LIBVA_DRIVER_NAME", "nvidia")
    hl.env("GBM_BACKEND", "nvidia-drm")
    hl.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia")
end

-----------------------
---- LOOK AND FEEL ----
-----------------------

hl.config({
    general = {
        -- Inner and outer gaps matching MangoWM setup
        gaps_in  = 0,
        gaps_out = 0,

        border_size = 2,

        col = {
            active_border   = "rgba(ffffff30)", -- Subtle premium active border
            inactive_border = "rgba(ffffff10)",
        },

        resize_on_border = false,
        allow_tearing = true,

        -- Using the native scrolling layout for Niri-like column behavior
        layout = "scrolling",
    },

    -- Hardware scanout optimizations (zero compositor overhead for fullscreen apps)
    render = {
        direct_scanout             = 2, -- Auto direct scanout for fullscreen windows/games
        expand_undersized_textures = true,
    },

    decoration = {
        rounding       = 12, -- Matches MangoWM border_radius
        rounding_power = 2,

        active_opacity   = 1.0,
        inactive_opacity = 1.0,

        shadow = {
            enabled      = true,
            range        = 4,
            render_power = 3,
            color        = 0xee1a1a1a,
        },

        -- Frosted glass blur (0.57 variant + proportional; old config kept in comments below)
        blur = {
            enabled        = true,
            size           = 6,
            passes         = 2,
            variant        = "heat_shimmer",
            proportional   = true,
            vibrancy       = 0.1696,
            popups         = false,
            ignore_opacity = true,
            xray           = false, -- Allows blur to render over other windows underneath
        },
        -- Old blur config (pre-0.57):
        -- blur = {
        --     enabled        = true,
        --     size           = 6,
        --     passes         = 2,
        --     vibrancy       = 0.1696,
        --     popups         = false,
        --     ignore_opacity = true,
        --     xray           = false,
        -- },

        -- Compiz-style window wobble (0.57)
        wobble = {
            enabled   = true,
            intensity = 0.25,
        },

        -- Gradient window inner glow (0.56)
        glow = {
            enabled        = true,
            range          = 6,
            render_power   = 2,
            color          = { colors = { 0x4433ccff, 0x4400ff99 }, angle = 45 },
            color_inactive = { colors = { 0x18555555, 0x18111111 }, angle = 45 },
        },
    },

    -- Native Scrolling Layout Configuration (equivalent to MangoWM scroller)
    scrolling = {
        fullscreen_on_one_column = true,
        column_width             = 0.5,
        focus_fit_method         = 1, -- fit into view
        follow_focus             = true,
        explicit_column_widths   = "0.5, 0.8, 1.0", -- Matches scroller_proportion_preset
        direction                = "right",
    },

    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
        vrr                     = 1, -- Adaptive Sync enabled
        render_unfocused_fps    = 15, -- Throttles redraws on background windows to conserve GPU/CPU
    },

    -- ca layout from xkb_rules_layout=ca
    input = {
        kb_layout    = "ca",
        kb_variant   = "",
        kb_model     = "",
        kb_options   = "",
        kb_rules     = "",
        follow_mouse = 1,
        sensitivity  = 0,
        touchpad = {
            natural_scroll = false,
        },
        tablet = {
            output = (hostname == "PwPoulet" or hostname == "") and "DP-1" or "",
        },
    },
})

-----------------
---- TABLETS ----
-----------------

-- On PwPoulet, bind Wacom tablet exclusively to the main display (DP-1)
if hostname == "PwPoulet" or hostname == "" then
    hl.device({
        name   = "wacom-graphire-pen",
        output = "DP-1",
    })
    hl.device({
        name   = "wacom-graphire-eraser",
        output = "DP-1",
    })
    hl.device({
        name   = "wacom-graphire",
        output = "DP-1",
    })
end

hl.gesture({
    fingers = 3,
    direction = "vertical",
    action = "workspace",
})

hl.gesture({
    fingers = 3,
    direction = "horizontal",
    action = "scroll_move",
})

--------------------
---- ANIMATIONS ----
--------------------

hl.curve("easeOutQuint",   { type = "bezier", points = { {0.23, 1},    {0.32, 1}    } })
hl.curve("easeInOutCubic", { type = "bezier", points = { {0.65, 0.05}, {0.36, 1}    } })
hl.curve("linear",         { type = "bezier", points = { {0, 0},       {1, 1}       } })
hl.curve("almostLinear",   { type = "bezier", points = { {0.5, 0.5},   {0.75, 1}    } })
hl.curve("quick",          { type = "bezier", points = { {0.15, 0},    {0.1, 1}     } })
hl.curve("easy",           { type = "spring", mass = 1, stiffness = 71.2633, dampening = 15.8273644 })

hl.animation({ leaf = "global",        enabled = true,  speed = 10,   bezier = "default" })
hl.animation({ leaf = "border",        enabled = true,  speed = 5.39, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows",       enabled = true,  speed = 4.79, spring = "easy" })
hl.animation({ leaf = "windowsIn",     enabled = true,  speed = 4.1,  spring = "easy",         style = "popin 87%" })
hl.animation({ leaf = "windowsOut",    enabled = true,  speed = 1.49, bezier = "linear",       style = "popin 87%" })
hl.animation({ leaf = "fadeIn",        enabled = true,  speed = 1.73, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut",       enabled = true,  speed = 1.46, bezier = "almostLinear" })
hl.animation({ leaf = "fade",          enabled = true,  speed = 3.03, bezier = "quick" })
hl.animation({ leaf = "layers",        enabled = true,  speed = 3.81, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn",      enabled = true,  speed = 4,    bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true,  speed = 1.5,  bezier = "linear",       style = "fade" })
hl.animation({ leaf = "fadeLayersIn",  enabled = true,  speed = 1.79, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true,  speed = 1.39, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces",    enabled = true,  speed = 1.94, bezier = "almostLinear", style = "slidevert" })
hl.animation({ leaf = "workspacesIn",  enabled = true,  speed = 1.21, bezier = "almostLinear", style = "slidevert" })
hl.animation({ leaf = "workspacesOut", enabled = true,  speed = 1.94, bezier = "almostLinear", style = "slidevert" })
hl.animation({ leaf = "zoomFactor",    enabled = true,  speed = 7,    bezier = "quick" })

---------------------
---- KEYBINDINGS ----
---------------------

local is_nixos = io.open("/etc/NIXOS", "r")
if is_nixos then
    is_nixos:close()
else
    local home = os.getenv("HOME") or ""
    local path = os.getenv("PATH") or "/usr/local/bin:/usr/bin:/bin"
    if home ~= "" and not path:find(home .. "/.nix-profile/bin", 1, true) then
        hl.env("PATH", home .. "/.nix-profile/bin:" .. path)
    end
end
local mainMod = is_nixos and "SUPER" or "ALT"
local secondaryMod = (mainMod == "ALT") and "CTRL" or "ALT"

-- Launchers
hl.bind(mainMod .. " + space", hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + T", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + B", hl.dsp.exec_cmd("firefox"))
hl.bind(mainMod .. " + D", hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + W", hl.dsp.exec_cmd("quickshell ipc call wallpaper toggle"))
hl.bind(mainMod .. " + C", hl.dsp.exec_cmd("quickshell ipc call controlcenter toggle"))
hl.bind(mainMod .. " + V", hl.dsp.exec_cmd("quickshell ipc call dashboard toggle"))

-- Scrolling Layout (0.56)
hl.bind(mainMod .. " + " .. secondaryMod .. " + C", hl.dsp.exec_cmd("hyprctl dispatch layoutmsg fit_into_view"))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd("hyprctl dispatch layoutmsg fit_expand"))
-- Application Switcher (Alt+Tab / Super+Tab)
hl.bind("ALT + Tab", hl.dsp.exec_cmd("quickshell ipc call switcher next; hyprctl dispatch submap switcher"))
hl.bind("ALT + SHIFT + Tab", hl.dsp.exec_cmd("quickshell ipc call switcher prev; hyprctl dispatch submap switcher"))
hl.bind(mainMod .. " + Tab", hl.dsp.exec_cmd("quickshell ipc call switcher next; hyprctl dispatch submap switcher"))
hl.bind(mainMod .. " + SHIFT + Tab", hl.dsp.exec_cmd("quickshell ipc call switcher prev; hyprctl dispatch submap switcher"))

hl.define_submap("switcher", function()
    -- Tab cycling while in switcher
    hl.bind("Tab", hl.dsp.exec_cmd("quickshell ipc call switcher next"))
    hl.bind("SHIFT + Tab", hl.dsp.exec_cmd("quickshell ipc call switcher prev"))
    hl.bind("ALT + Tab", hl.dsp.exec_cmd("quickshell ipc call switcher next"))
    hl.bind("ALT + SHIFT + Tab", hl.dsp.exec_cmd("quickshell ipc call switcher prev"))
    hl.bind(mainMod .. " + Tab", hl.dsp.exec_cmd("quickshell ipc call switcher next"))
    hl.bind(mainMod .. " + SHIFT + Tab", hl.dsp.exec_cmd("quickshell ipc call switcher prev"))

    -- Arrow keys navigation
    hl.bind("right", hl.dsp.exec_cmd("quickshell ipc call switcher next"))
    hl.bind("down", hl.dsp.exec_cmd("quickshell ipc call switcher next"))
    hl.bind("left", hl.dsp.exec_cmd("quickshell ipc call switcher prev"))
    hl.bind("up", hl.dsp.exec_cmd("quickshell ipc call switcher prev"))

    -- Confirmation and dismissal
    hl.bind("Return", hl.dsp.exec_cmd("quickshell ipc call switcher release; hyprctl dispatch submap reset"))
    hl.bind("Escape", hl.dsp.exec_cmd("quickshell ipc call switcher close; hyprctl dispatch submap reset"))

    -- Release modifiers to switch (when leaving Alt or Super)
    hl.bind("Alt_L", hl.dsp.exec_cmd("quickshell ipc call switcher release; hyprctl dispatch submap reset"), { release = true })
    hl.bind("Alt_R", hl.dsp.exec_cmd("quickshell ipc call switcher release; hyprctl dispatch submap reset"), { release = true })
    hl.bind("Super_L", hl.dsp.exec_cmd("quickshell ipc call switcher release; hyprctl dispatch submap reset"), { release = true })
    hl.bind("Super_R", hl.dsp.exec_cmd("quickshell ipc call switcher release; hyprctl dispatch submap reset"), { release = true })
end)

-- Window Actions
hl.bind(mainMod .. " + X", hl.dsp.window.close())
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen({ action = "toggle" }))
hl.bind(mainMod .. " + G", hl.dsp.window.float({ action = "toggle" }))

-- Column/Window Focus & Window Moving (Horizontal)
hl.bind("CTRL + " .. mainMod .. " + left", hl.dsp.layout("move -col"))
hl.bind("CTRL + " .. mainMod .. " + right", hl.dsp.layout("move +col"))
hl.bind("CTRL + " .. mainMod .. " + SHIFT + left", hl.dsp.layout("swapcol l"))
hl.bind("CTRL + " .. mainMod .. " + SHIFT + right", hl.dsp.layout("swapcol r"))

-- Sizing Preset Switch (Niri-style cycle between 50%, 80%, 100%)
hl.bind(mainMod .. " + M", hl.dsp.layout("colresize +conf"))

-- Window Resizing (Horizontal)
hl.bind(mainMod .. " + SHIFT + left", hl.dsp.layout("colresize -0.05"))
hl.bind(mainMod .. " + SHIFT + right", hl.dsp.layout("colresize +0.05"))

-- Workspace Navigation (Vertical Emulation)
hl.bind("CTRL + " .. mainMod .. " + up", hl.dsp.focus({ workspace = "-1" }))
hl.bind("CTRL + " .. mainMod .. " + down", hl.dsp.focus({ workspace = "+1" }))
hl.bind("CTRL + " .. mainMod .. " + SHIFT + up", hl.dsp.window.move({ workspace = "-1" }))
hl.bind("CTRL + " .. mainMod .. " + SHIFT + down", hl.dsp.window.move({ workspace = "+1" }))

-- Switching / Moving using numbers 1 to 10
for i = 1, 10 do
    local key = i % 10
    hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = tostring(i) }))
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = tostring(i) }))
end

-- Mouse Bindings
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })
hl.bind(mainMod .. " + " .. secondaryMod .. " + mouse:272", hl.dsp.window.resize(), { mouse = true })

-- Hardware / Media Keys
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1.5 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1.5 @DEFAULT_AUDIO_SINK@ 5%-"), { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl set +5%"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%-"), { locked = true, repeating = true })

-- Screenshots
hl.bind("Print", hl.dsp.exec_cmd("grim -g \"$(slurp)\" - | wl-copy"))
hl.bind("CTRL + Print", hl.dsp.exec_cmd("grim - | wl-copy"))
hl.bind("ALT + Print", hl.dsp.exec_cmd("grim -o $(hyprctl monitors -j | jq -r '.[] | select(.focused) | .name') - | wl-copy"))

-- Lock / Switch to SDDM Greeter cleanly
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("dbus-send --system --type=method_call --print-reply --dest=org.freedesktop.DisplayManager /org/freedesktop/DisplayManager/Seat0 org.freedesktop.DisplayManager.Seat.SwitchToGreeter"))

-- Bluelight Filter Toggle
hl.bind(mainMod .. " + N", hl.dsp.exec_cmd("/home/niwatorichan/.config/waybar/scripts/wlsunset.sh toggle"))

-- Configuration Reload Bind
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd("hyprctl reload"))

--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

-- Suppress Maximize Requests
hl.window_rule({
    name = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

-- Fix dragging issues with XWayland
hl.window_rule({
    name = "fix-xwayland-drags",
    match = {
        class = "^$",
        title = "^$",
        xwayland = true,
        float = true,
        fullscreen = false,
        pin = false,
    },
    no_focus = true,
})

-- Suppress Wine / Proton / DirectX dummy and helper windows
hl.window_rule({
    name = "suppress-wine-dummy-windows",
    match = {
        title = "^(Default IME|MSCTFIME UI|OleMainThreadWndName|Wine System Tray|Direct3D.*|IDirect3D.*|Wine Gecko Installer|Wine Mono Installer)$",
    },
    no_focus = true,
    no_initial_focus = true,
})

-- Suppress Wine/Proton background daemons and service processes
hl.window_rule({
    name = "suppress-wine-daemons",
    match = {
        class = "^(wineboot\\.exe|services\\.exe|winedevice\\.exe|plugplay\\.exe|tabtip\\.exe|conhost\\.exe|svchost\\.exe|rpcss\\.exe|rundll32\\.exe|gldriverquery|vulkandriverquery|fossilize-replay|pressure-vessel|UnityCrashHandler.*|CrashReportClient.*)$",
    },
    no_focus = true,
    no_initial_focus = true,
})

-- Allow immediate tearing for Steam/Proton games to minimize latency without affecting desktop
hl.window_rule({
    name = "steam-games-tearing",
    match = { class = "^(steam_app_.*)$" },
    immediate = true,
})

-- On PwPoulet, ensure all games and emulators open on DP-1 (main 144Hz VRR display)
if hostname == "PwPoulet" or hostname == "" then
    local game_classes = {
        "^(steam_app_.*)$",               -- Steam games (Native and Proton)
        "^([Gg]amescope)$",               -- Gamescope sessions
        "^([Ll]utris)$",                  -- Lutris games
        "^([Hh]eroic)$",                  -- Heroic Games Launcher
        ".*\\.exe$",                      -- Wine/Proton Windows executables
        ".*\\.EXE$",                      -- Wine/Proton Windows executables
        "^([Rr]pcs3)$",                   -- RPCS3 PS3 Emulator
        "^([Rr]yujinx)$",                 -- Ryujinx Switch Emulator
        "^([Pp]csx2.*)$",                 -- PCSX2 PS2 Emulator
        "^([Rr]etroarch)$",               -- RetroArch
        "^([Dd]olphin-emu)$",             -- Dolphin GameCube/Wii Emulator
        "^([Dd]uckstation.*)$",           -- DuckStation PS1 Emulator
        "^([Vv]ita3[Kk])$",               -- Vita3K PS Vita Emulator
        "^([Xx]enia.*)$",                 -- Xenia Xbox 360 Emulator
        "^([Yy]uzu|[Ss]uyu|[Ee]den)$",    -- Yuzu/Suyu/Eden Switch Emulators
        "^([Ee][Ss]-[Dd][Ee])$",          -- EmulationStation Desktop Edition
        "^([Mm]inecraft.*)$",             -- Minecraft
    }

    for idx, pat in ipairs(game_classes) do
        hl.window_rule({
            name = "games-on-dp1-" .. idx,
            match = { class = pat },
            monitor = "DP-1",
        })
    end

    -- Steam Big Picture mode
    hl.window_rule({
        name = "steam-bigpicture-on-dp1",
        match = { class = "^(steam)$", title = "^(Steam Big Picture Mode)$" },
        monitor = "DP-1",
    })

    -- Steam notification toasts and helper popups
    hl.window_rule({
        name = "steam-notificationtoasts",
        match = { title = "^(notificationtoasts.*)$" },
        no_focus = true,
        no_initial_focus = true,
        float = true,
    })
end

-- Default: disable blur on all regular windows for maximum performance
hl.window_rule({
    name = "default-no-blur",
    match = { class = ".*" },
    no_blur = true,
})

-- Explicitly enable blur only on selected styled applications
hl.window_rule({
    name = "kitty-blur",
    match = { class = "kitty" },
    no_blur = false,
})

hl.window_rule({
    name = "thunar-blur",
    match = { class = "[Tt]hunar" },
    no_blur = false,
    opacity = "0.85 0.75",
})

hl.window_rule({
    name = "luciole-blur",
    match = { class = "^(dev\\.noctalia\\.luciole(-chooser)?)$" },
    no_blur = false,
    opacity = "0.85 0.75",
})

hl.window_rule({
    name = "zed-blur",
    match = { class = "dev.zed.Zed" },
    no_blur = false,
    opacity = "0.90 0.80",
})

hl.window_rule({
    name = "antigravity-blur",
    match = { class = "antigravity" },
    no_blur = false,
    opacity = "0.90 0.80",
})

hl.window_rule({
    name = "discord-blur",
    match = { class = "^([Dd]iscord|vesktop|WebCord)$" },
    no_blur = false,
    opacity = "0.90 0.80",
})

hl.window_rule({
    name = "ferdium-blur",
    match = { class = "^([Ff]erdium)$" },
    no_blur = false,
    opacity = "0.90 0.80",
})

hl.window_rule({
    name = "blueman-blur",
    match = { class = "blueman-manager" },
    no_blur = false,
    opacity = "0.85 0.75",
})

hl.window_rule({
    name = "blueman-float",
    match = { class = "^(blueman-manager)$" },
    float = true,
})

hl.window_rule({
    name = "xarchiver-blur",
    match = { class = "[Xx]archiver" },
    no_blur = false,
    opacity = "0.85 0.75",
})

hl.window_rule({
    name = "xarchiver-float",
    match = { class = "^([Xx]archiver)$" },
    float = true,
})

hl.window_rule({
    name = "nm-connection-editor-float",
    match = { class = "^(nm-connection-editor)$" },
    float = true,
})

hl.window_rule({
    name = "wofi-blur",
    match = { class = "wofi" },
    no_blur = false,
    opacity = "0.85 0.75",
})

-- Float and center the "About This System" fastfetch terminal
hl.window_rule({
    name = "nixos-about-float",
    match = { class = "nixos-about" },
    float = true,
    size = "1000 600",
    center = true,
})

hl.window_rule({
    name = "nixos-about-blur",
    match = { class = "nixos-about" },
    no_blur = false,
    opacity = "0.90 0.85",
})

hl.window_rule({
    name  = "quickshell-float",
    match = { class = "^(quickshell)$" },
    float = true,
})

hl.window_rule({
    name  = "quickshell-noblur",
    match = { class = "^(quickshell)$", title = "^(quickshell)$" },
    no_blur = true,
})

---------------------
---- LAYER RULES ----
---------------------

-- Frosted glass blur applied to waybar, fuzzel, and mako background layers
hl.layer_rule({
    name  = "blur-waybar",
    match = { namespace = "waybar" },
    blur  = true,
})

hl.layer_rule({
    name  = "blur-quickshell",
    match = { namespace = "^(quickshell.*)$" },
    blur  = true,
    ignore_alpha = 0.3,
})

hl.layer_rule({
    name  = "blur-fuzzel",
    match = { namespace = "^(fuzzel|launcher)$" },
    blur  = true,
    ignore_alpha = 0.01,
})

hl.layer_rule({
    name         = "blur-notifications",
    match        = { namespace = "^(notifications|mako)$" },
    blur         = true,
    ignore_alpha = 0.2,
})

hl.layer_rule({
    name  = "blur-wofi",
    match = { namespace = "wofi" },
    blur  = true,
    ignore_alpha = 0.5,
})
