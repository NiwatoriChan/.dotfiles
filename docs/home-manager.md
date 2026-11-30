# Home Manager Configuration

This page outlines the user-level configuration managed via Home Manager in the `home/` folder. Home Manager handles personal package management, user environments, git credentials, shell configs, and desktop theming.

---

## 📂 Structure & Profile Baseline

In `home/common/default.nix`, the user environment is defined for username `niwatorichan` targeting `/home/niwatorichan`:

- **Home Manager**: Enabled to manage itself (`programs.home-manager.enable = true`).
- **State Version**: Set to `26.05`.
- **Modularity**: Imports git, shell, and user packages.

---

## 🐚 Zsh & Powerlevel10k Setup

Defined in `home/common/shell.nix`, the shell config is a modern, fully-featured Zsh environment:

### Features & Addons
- **Completion**: Enabled natively (`enableCompletion = true`).
- **Autosuggestions**: Enabled (`autosuggestion.enable = true`) to show commands as you type.
- **Syntax Highlighting**: Enabled (`syntaxHighlighting.enable = true`) to colorize commands.
- **History Tuning**: Keeps up to 10,000 entries, saving to `~/.zsh_history` while ignoring all sequential duplicates.

### 🎨 Powerlevel10k Theme
The interactive Powerlevel10k prompt is integrated directly via the Nix package manager:
- Package: `pkgs.zsh-powerlevel10k`
- Configuration: Sourced dynamically from `./home/common/p10k.zsh` mapped to `~/.p10k.zsh`.

### ⌨️ Shell Aliases
Quick-command aliases are defined to speed up common tasks:
```zsh
alias ll="ls -l"                      # Long listing format
alias edit="sudo -e"                  # Securely edit files as root
alias update="sudo nixos-rebuild switch"  # Rebuild the NixOS configuration
alias nu="$HOME/.dotfiles/nu"          # Helper CLI script accessible from anywhere
```

---

## 🐙 Git Configuration

Defined in `home/common/git.nix`, global Git variables are declared cleanly:

```nix
programs.git = {
  enable = true;
  settings = {
    user = {
      name = "niwatorichan";
      email = "charloslivro2@gmail.com";
    };
    init.defaultBranch = "main";
    pull.rebase = true;
  };
};
```

- **Rebase Pulls**: Configured by default (`pull.rebase = true`) to keep git history linear.
- **Default Branch**: Set to `main` for new repositories.

---

## 📦 User Packages

Located in `home/common/packages.nix`, this file provides an empty slot for user-level packages. 
> [!TIP]
> Use this file to install CLI utilities or user-specific graphical apps that you want isolated to your user account without modifying the system-level packages in `/hosts/common/packages.nix`.

---

## 🐧 Standalone Hyprland on Any Linux

For non-NixOS Linux distributions (Arch, Fedora, Ubuntu, Debian, etc.), `home/hyprland-linux.nix` provides a standalone Home Manager profile exposed via `homeConfigurations` in `flake.nix` without affecting any NixOS host configuration.

### Apply the Configuration

With Nix (flakes enabled) installed on any Linux distro:

```bash
# First-time bootstrap (if home-manager is not yet installed)
nix run home-manager/master -- switch --flake ~/.dotfiles#niwatorichan

# Subsequent updates (or simply run the `update` zsh alias)
home-manager switch --flake ~/.dotfiles#niwatorichan
```

Available targets:
- `#niwatorichan` (defaults to `x86_64-linux`)
- `#niwatorichan@x86_64-linux`
- `#niwatorichan@aarch64-linux`

### First-Time GPU Setup (Non-NixOS)

`targets.genericLinux.gpu.enable` is enabled so Nix-built OpenGL/Vulkan applications (Hyprland, Kitty, Quickshell) can use GPU acceleration on non-NixOS systems. After running `home-manager switch`, run the `sudo /nix/store/.../bin/non-nixos-gpu-setup` command printed in the output (once, or whenever drivers update).

For proprietary NVIDIA drivers, configure `targets.genericLinux.gpu.nvidia` in `home/hyprland-linux.nix` with your host driver version and hash.

### Starting Hyprland

- **From a TTY**: run `start-hyprland` (installed into `~/.nix-profile/bin`).
- **From a Display Manager (SDDM/GDM/greetd)**: create `/usr/share/wayland-sessions/hyprland-nix.desktop` pointing `Exec=` to `/home/niwatorichan/.nix-profile/bin/start-hyprland`.
