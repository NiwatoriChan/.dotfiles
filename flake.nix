{
  nixConfig = {
    extra-substituters = [
      "https://cache.lantian.pub/lantian"
      "https://jovian.cachix.org"
      "https://noctalia.cachix.org"
    ];
    extra-trusted-public-keys = [
      "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ="
      "jovian.cachix.org-1:8Vq4Txku6VZIRhYrHYki3Ab9XHJRoWmdYqMqj4rB/Uc="
      "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
    ];
  };

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    nixpkgs-26_11.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Home-Manager has not branched `release-26.11` yet (`master` currently targets 26.11).
    # Switch this to `github:nix-community/home-manager/release-26.11` once branched.
    home-manager-26_11 = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs-26_11";
    };

    home-manager-unstable = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    # Not pinned to our nixpkgs on purpose: these ship packages built against
    # their own nixpkgs so their binary caches keep hitting.
    nix-cachyos-kernel.url = "github:xddxdd/nix-cachyos-kernel/release";
    luciole.url = "github:noctalia-dev/luciole/cachix";

    mangowm = {
      url = "github:mangowm/mango";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    custom-packages = {
      url = "github:Rishabh5321/custom-packages-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Savage (the only Jovian host) runs on nixpkgs-unstable.
    jovian = {
      url = "github:Jovian-Experiments/Jovian-NixOS";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      nixpkgs-26_11,
      nixpkgs-unstable,
      home-manager,
      home-manager-26_11,
      home-manager-unstable,
      ...
    }@inputs:
    let
      insecurePackages = import ./lib/insecure-packages.nix;

      sharedArgsFor =
        system:
        let
          mkPkgs =
            src:
            import src {
              inherit system;
              config.allowUnfree = true;
              config.permittedInsecurePackages = insecurePackages;
            };
          pkgs-unstable = mkPkgs nixpkgs-unstable;
          pkgs-stable = mkPkgs nixpkgs;
        in
        {
          customPackages = {
            brave-origin =
              if
                inputs.custom-packages.packages ? ${system}
                && inputs.custom-packages.packages.${system} ? brave-origin
              then
                inputs.custom-packages.packages.${system}.brave-origin
              else
                pkgs-unstable.writeShellScriptBin "brave-origin" "echo 'brave-origin is not supported on ${system}'";
          };
          inherit inputs pkgs-unstable pkgs-stable;
        };

      sharedKernelAndCache =
        {
          config,
          pkgs,
          lib,
          ...
        }:
        {
          nixpkgs.overlays = [
            inputs.nix-cachyos-kernel.overlays.pinned
          ];

          boot.kernelPackages = lib.mkIf (config.networking.hostName != "Savage") pkgs.linuxPackages_latest;
        };

      # Build a NixOS host with Home-Manager wired in.
      #   name         – host name (informational; the key in nixosConfigurations is what counts)
      #   system       – target platform
      #   nixpkgs'/hm  – channel and Home-Manager flavour (stable by default)
      #   hostDir      – ./hosts/<dir>
      #   homeFile     – ./home/<file>.nix
      #   extraModules – modules inserted before the host directory
      mkHost =
        {
          name,
          system ? "x86_64-linux",
          nixpkgs' ? nixpkgs,
          hm ? home-manager,
          hostDir,
          homeFile,
          extraModules ? [ ],
        }:
        let
          sharedArgs = sharedArgsFor system;
        in
        nixpkgs'.lib.nixosSystem {
          inherit system;
          specialArgs = sharedArgs;
          modules = extraModules ++ [
            hostDir

            # Home-Manager as NixOS module
            hm.nixosModules.home-manager
            (
              { pkgs, ... }:
              {
                home-manager.useGlobalPkgs = true;
                home-manager.useUserPackages = true;
                home-manager.backupCommand = "${pkgs.writeShellScript "hm-backup" ''
                  mv -f "$1" "$1.hm-bak"
                ''}";
                home-manager.extraSpecialArgs = sharedArgs;
                home-manager.users.niwatorichan = import homeFile;
              }
            )
          ];
        };

      # Build a standalone Home-Manager configuration (for non-NixOS Linux).
      #   system        – target platform
      #   nixpkgs'/hm   – channel and Home-Manager flavour (26.11 for Hyprland 0.57+ Lua support)
      #   modules       – Home-Manager modules to include
      #   username      – optional username override (defaults to home/common/default.nix)
      #   homeDirectory – optional home directory override
      mkHome =
        {
          system ? "x86_64-linux",
          nixpkgs' ? nixpkgs-26_11,
          hm ? home-manager-26_11,
          modules,
          username ? null,
          homeDirectory ? null,
        }:
        let
          pkgs = import nixpkgs' {
            inherit system;
            config.allowUnfree = true;
            config.permittedInsecurePackages = insecurePackages;
          };
          sharedArgs = sharedArgsFor system;
        in
        hm.lib.homeManagerConfiguration {
          inherit pkgs;
          extraSpecialArgs = sharedArgs;
          modules =
            modules
            ++ nixpkgs'.lib.optional (username != null || homeDirectory != null) (
              { lib, ... }:
              {
                home.username = lib.mkIf (username != null) (lib.mkForce username);
                home.homeDirectory = lib.mkIf (homeDirectory != null) (lib.mkForce homeDirectory);
              }
            );
        };

      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems =
        f: nixpkgs.lib.genAttrs supportedSystems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      nixosConfigurations = {
        # --- PotatoMonster — MangoWM Desktop ---
        PotatoMonster = mkHost {
          name = "PotatoMonster";
          nixpkgs' = nixpkgs-26_11;
          hm = home-manager-26_11;
          hostDir = ./hosts/potatomonster;
          homeFile = ./home/potatomonster.nix;
          extraModules = [
            sharedKernelAndCache
            inputs.mangowm.nixosModules.mango
          ];
        };

        # --- PetitOeuf — Laptop Configuration ---
        PetitOeuf = mkHost {
          name = "PetitOeuf";
          hostDir = ./hosts/petitoeuf;
          homeFile = ./home/petitoeuf.nix;
          extraModules = [
            sharedKernelAndCache
            inputs.mangowm.nixosModules.mango
          ];
        };

        # --- PwPoulet — KDE Plasma 6 Desktop ---
        PwPoulet = mkHost {
          name = "PwPoulet";
          nixpkgs' = nixpkgs-26_11;
          hm = home-manager-26_11;
          hostDir = ./hosts/pwpoulet;
          homeFile = ./home/pwpoulet.nix;
          extraModules = [ sharedKernelAndCache ];
        };

        # --- Jeff — Headless ---
        Jeff = mkHost {
          name = "Jeff";
          nixpkgs' = nixpkgs-26_11;
          hm = home-manager-26_11;
          hostDir = ./hosts/jeff;
          homeFile = ./home/jeff.nix;
          extraModules = [ sharedKernelAndCache ];
        };

        # --- Savage — Steam Deck LCD ---
        Savage = mkHost {
          name = "Savage";
          nixpkgs' = nixpkgs-unstable;
          hm = home-manager-unstable;
          hostDir = ./hosts/savage;
          homeFile = ./home/savage.nix;
          extraModules = [
            sharedKernelAndCache
            inputs.jovian.nixosModules.default
          ];
        };
      };

      homeConfigurations = {
        # --- Standalone Hyprland on any Linux (x86_64 default) ---
        "niwatorichan" = mkHome {
          modules = [ ./home/hyprland-linux.nix ];
        };
        "niwatorichan@x86_64-linux" = mkHome {
          system = "x86_64-linux";
          modules = [ ./home/hyprland-linux.nix ];
        };
        "niwatorichan@aarch64-linux" = mkHome {
          system = "aarch64-linux";
          modules = [ ./home/hyprland-linux.nix ];
        };
      };

      formatter = forAllSystems (pkgs: pkgs.nixfmt);

      # `nix flake check` builds every host and standalone home config of the current platform.
      # Use `nix flake check --no-build` for a fast evaluation-only pass.
      checks = forAllSystems (
        pkgs:
        (nixpkgs.lib.mapAttrs' (n: c: nixpkgs.lib.nameValuePair "host-${n}" c.config.system.build.toplevel)
          (
            nixpkgs.lib.filterAttrs (
              _: c: c.pkgs.stdenv.hostPlatform.system == pkgs.stdenv.hostPlatform.system
            ) self.nixosConfigurations
          )
        )
        // (nixpkgs.lib.mapAttrs' (n: c: nixpkgs.lib.nameValuePair "home-${n}" c.activationPackage) (
          nixpkgs.lib.filterAttrs (
            _: c: c.pkgs.stdenv.hostPlatform.system == pkgs.stdenv.hostPlatform.system
          ) self.homeConfigurations
        ))
      );

      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          packages = [
            pkgs.nixfmt
            pkgs.statix
            pkgs.deadnix
            pkgs.nixd
            inputs.agenix.packages.${pkgs.stdenv.hostPlatform.system}.default
          ];
        };
      });
    };
}
