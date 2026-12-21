# Development profile — development tools like Cursor, Antigravity, and Zed
{ pkgs, pkgs-unstable, inputs, ... }:

{
  environment.systemPackages = [
    inputs.antigravity-nix.packages.${pkgs.stdenv.hostPlatform.system}.google-antigravity-ide
    pkgs-unstable.zed-editor
    pkgs-unstable.uv
  ];
}
