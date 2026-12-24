# LM Studio headless server (llmster) + Qwen 3.5 9B
#
# Notes:
# - Upstream `llmster` is not packaged in nixpkgs, so this module provides an
#   FHS wrapper (`lmstudio-fhs`) for installing and running `lms` / `llmster`
#   without the Electron GUI.
# - First-time setup on Jeff (run once as `niwatorichan`):
#     lmstudio-fhs -c 'curl -fsSL https://lmstudio.ai/install.sh | bash'
#     lmstudio-fhs -c '~/.lmstudio/bin/lms get Qwen/Qwen3.5-9B@q4_k_m -y'
# - Jeff has a GTX 1070 (8 GB VRAM, Pascal). Full BF16 Qwen3.5-9B (~18 GB)
#   will not fit in VRAM; use a Q4_K_M quantization (~6 GB) instead.
{ pkgs, ... }:

let
  username = "niwatorichan";
  homeDir = "/home/${username}";
  lmsBin = "${homeDir}/.lmstudio/bin/lms";

  # Model identifier to load in LM Studio (override if you pick a different quant)
  modelId = "qwen/qwen3.5-9b";
  serverPort = 1234;

  lmstudioFhs = pkgs.buildFHSEnv {
    name = "lmstudio-fhs";
    targetPkgs =
      pkgs': with pkgs'; [
        bash
        curl
        glibc
        gcc.cc.lib
        zlib
        openssl
        libgomp
        stdenv.cc.cc.lib
      ];
    runScript = "bash";
  };

  lmsStart = pkgs.writeShellScript "llmster-start" ''
    set -euo pipefail
    if [ ! -x "${lmsBin}" ]; then
      echo "llmster is not installed at ${lmsBin}."
      echo "Install it once with: lmstudio-fhs -c 'curl -fsSL https://lmstudio.ai/install.sh | bash'"
      exit 1
    fi
    exec ${lmstudioFhs}/bin/lmstudio-fhs -c '
      set -euo pipefail
      "${lmsBin}" daemon up
      "${lmsBin}" load "${modelId}" --yes || echo "Warning: could not auto-load ${modelId} (download it with: lms get ${modelId})"
      "${lmsBin}" server start --bind 0.0.0.0 --port ${toString serverPort}
    '
  '';

  lmsStop = pkgs.writeShellScript "llmster-stop" ''
    if [ -x "${lmsBin}" ]; then
      ${lmstudioFhs}/bin/lmstudio-fhs -c '"${lmsBin}" daemon down' || true
    fi
  '';
in
{
  environment.systemPackages = [
    lmstudioFhs
  ];

  # Expose the OpenAI-compatible LM Studio API on the local network
  networking.firewall.allowedTCPPorts = [ serverPort ];

  systemd.services.llmster = {
    description = "LM Studio headless server (llmster) with Qwen 3.5 9B";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];

    environment = {
      HOME = homeDir;
    };

    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      User = username;
      Group = "users";
      ExecStart = lmsStart;
      ExecStop = lmsStop;
      LimitMEMLOCK = "infinity";
    };
  };
}
