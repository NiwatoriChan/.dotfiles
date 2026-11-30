# VMware Workstation host virtualisation module
{ pkgs, lib, ... }:

{
  # Enable VMware Workstation host support
  virtualisation.vmware.host.enable = true;

  # Workaround: nixpkgs' vmware-modules uses VMware's custom Makefile instead of
  # kbuild modules_install, so kmodigest never runs to generate the .ko.cer files
  # expected by aggregateModules.
  nixpkgs.overlays = lib.mkAfter [
    (final: prev:
      let
        addVmwareCer = kfinal: kprev: {
          vmware = kprev.vmware.overrideAttrs (old: {
            postInstall = (old.postInstall or "") + ''
              for mod in "$out"/lib/modules/*/misc/*.ko; do
                if [ -f "$mod" ] && [ ! -f "$mod.cer" ]; then
                  ${final.lib.getExe final.buildPackages.kmodigest} "$mod"
                fi
              done
            '';
          });
        };
      in
      {
        kernelPackagesExtensions = (prev.kernelPackagesExtensions or [ ]) ++ [ addVmwareCer ];
      }
      // lib.optionalAttrs (prev ? cachyosKernels) {
        cachyosKernels = prev.cachyosKernels // {
          linuxPackages-cachyos-latest = prev.cachyosKernels.linuxPackages-cachyos-latest.extend addVmwareCer;
        };
      }
    )
  ];
}
