# Savage home-manager profile
{ ... }:

{
  imports = [
    ./common
  ];

  # nixos-unstable bumped to 27.05 before home-manager/master branched release-26.11
  #home.enableNixpkgsReleaseCheck = false;
}
