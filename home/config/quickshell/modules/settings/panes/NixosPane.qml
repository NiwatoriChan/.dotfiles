import QtQuick 6.10
import QtQuick.Layouts 6.10
import QtQuick.Controls 6.10
import Quickshell
import "../../../services" as QsServices
import "../../../config" as QsConfig
import "../components"

ScrollView {
    id: root

    readonly property var pywal: QsServices.Pywal
    readonly property var config: QsConfig.Config
    readonly property string dotfilesDir: `${Quickshell.env("HOME")}/.dotfiles`
    readonly property string nuScript: `${dotfilesDir}/nu`

    clip: true
    contentWidth: availableWidth
    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

    function runInTerminal(title: string, cmd: string): void {
        const term = Array.isArray(config.launcher.terminalCommand) && config.launcher.terminalCommand.length > 0
            ? config.launcher.terminalCommand[0]
            : "kitty"
        Quickshell.execDetached([
            term, "--title", title, "-e", "bash", "-lc",
            `${cmd}; status=$?; echo ""; echo "Done (exit $status). Press Enter to close..."; read -r`
        ])
    }

    ColumnLayout {
        width: root.availableWidth
        spacing: 14

        // Primary NixOS ./nu workflows
        SettingsCard {
            title: "NixOS Rebuild & Sync"
            subtitle: "Runs your ~/.dotfiles/nu helper in an interactive terminal"
            icon: "󱄅"
            iconColor: pywal.primary

            SettingsRow {
                title: "Rebuild System"
                subtitle: "./nu rebuild — Build & switch current NixOS host"
                icon: "󰑓"
                iconColor: pywal.primary

                SettingsButton {
                    label: "Rebuild"
                    icon: "󰐊"
                    variant: "primary"
                    onClicked: root.runInTerminal("NixOS Rebuild", `"${root.nuScript}" rebuild`)
                }
            }

            SettingsRow {
                title: "Full Sync, Update & Rebuild"
                subtitle: "./nu sur — Pull dotfiles, update flake inputs, and switch"
                icon: "󰚰"
                iconColor: pywal.success

                SettingsButton {
                    label: "Run SUR"
                    icon: "󰚰"
                    variant: "tonal"
                    onClicked: root.runInTerminal("NixOS SUR", `"${root.nuScript}" sur`)
                }
            }

            SettingsRow {
                title: "Update Flake Inputs"
                subtitle: "./nu update — Refresh flake.lock without switching"
                icon: "󰇚"
                iconColor: pywal.info

                SettingsButton {
                    label: "Update Flake"
                    icon: "󰇚"
                    variant: "tonal"
                    onClicked: root.runInTerminal("Flake Update", `"${root.nuScript}" update`)
                }
            }

            SettingsRow {
                title: "Sync Dotfiles"
                subtitle: "./nu sync — Git pull --rebase from origin/main"
                icon: "󰓂"
                iconColor: pywal.secondary

                SettingsButton {
                    label: "Git Sync"
                    icon: "󰓂"
                    variant: "tonal"
                    onClicked: root.runInTerminal("Dotfiles Sync", `"${root.nuScript}" sync`)
                }
            }
        }

        // Maintenance & Store
        SettingsCard {
            title: "Store & Diagnostics"
            subtitle: "Verify builds, inspect generations, and reclaim disk space"
            icon: "󰃢"
            iconColor: pywal.warning

            SettingsRow {
                title: "Check Configuration"
                subtitle: "./nu check — Verify system configurations evaluate & build cleanly"
                icon: "󰄬"
                iconColor: pywal.success

                SettingsButton {
                    label: "Flake Check"
                    icon: "󰄬"
                    onClicked: root.runInTerminal("Nix Flake Check", `"${root.nuScript}" check`)
                }
            }

            SettingsRow {
                title: "List System Generations"
                subtitle: "View installed NixOS generations available for rollback"
                icon: "󰋚"
                iconColor: pywal.info

                SettingsButton {
                    label: "Generations"
                    icon: "󰋚"
                    onClicked: root.runInTerminal("NixOS Generations", "nixos-rebuild list-generations")
                }
            }

            SettingsRow {
                title: "Clean & Optimize Nix Store"
                subtitle: "./nu clean — Collect garbage and deduplicate /nix/store"
                icon: "󰃢"
                iconColor: pywal.error

                SettingsButton {
                    label: "Clean Store"
                    icon: "󰃢"
                    variant: "danger"
                    onClicked: root.runInTerminal("Nix Store Clean", `"${root.nuScript}" clean`)
                }
            }
        }

        // Quick Workspace Shortcuts
        SettingsCard {
            title: "Dotfiles Workspace"
            subtitle: root.dotfilesDir
            icon: "󰉋"
            iconColor: pywal.tertiary

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                SettingsButton {
                    label: "Terminal in ~/.dotfiles"
                    icon: "󰆍"
                    variant: "primary"
                    onClicked: Quickshell.execDetached(["kitty", "--directory", root.dotfilesDir])
                }

                SettingsButton {
                    label: "Open in Zed"
                    icon: "󰨞"
                    onClicked: Quickshell.execDetached(["zeditor", root.dotfilesDir])
                }

                SettingsButton {
                    label: "Open in Files"
                    icon: "󰉋"
                    onClicked: Quickshell.execDetached(["thunar", root.dotfilesDir])
                }
            }
        }
    }
}
