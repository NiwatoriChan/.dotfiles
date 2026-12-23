# Forgejo self-hosted Git forge service configuration
{ config, pkgs, ... }:

let
  forgejoDataDir = "/mnt/exp6/EXP6/Forgejo";
  forgejoPort = 3000;
  forgejoDomain = "forgejo.jeff.lan";
  cfg = config.services.forgejo;
in
{
  # Use a dedicated `git` system user so SSH clone URLs use `git@forgejo.jeff.lan:owner/repo.git`
  users.users.git = {
    home = cfg.stateDir;
    useDefaultShell = true;
    group = cfg.group;
    isSystemUser = true;
  };
  users.groups.git = { };

  # Allow the `git` user in OpenSSH (merges with `AllowUsers = [ "niwatorichan" ]` from base.nix)
  services.openssh.settings.AllowUsers = [ "git" ];

  services.forgejo = {
    enable = true;
    user = "git";
    group = "git";
    stateDir = "/var/lib/forgejo";

    # Keep SQLite DB & .ssh on local disk, store repositories, LFS, and dumps on RAID5
    repositoryRoot = "${forgejoDataDir}/repositories";
    database.type = "sqlite3";

    lfs = {
      enable = true;
      contentDir = "${forgejoDataDir}/lfs";
    };

    dump = {
      enable = true;
      type = "tar.zst";
      backupDir = "${forgejoDataDir}/backups";
      interval = "04:31";
      age = "4w";
    };

    settings = {
      DEFAULT = {
        APP_NAME = "Jeff Forgejo";
      };

      server = {
        DOMAIN = forgejoDomain;
        ROOT_URL = "https://${forgejoDomain}/";
        HTTP_ADDR = "127.0.0.1";
        HTTP_PORT = forgejoPort;
        SSH_DOMAIN = forgejoDomain;
        SSH_PORT = 22;
        DISABLE_SSH = false;
      };

      session = {
        COOKIE_SECURE = true;
      };

      service = {
        # Set to true after creating your initial admin account if you want to close signups
        DISABLE_REGISTRATION = false;
      };

      actions = {
        ENABLED = true;
      };
    };
  };

  # Ensure RAID5 Forgejo directories exist before Forgejo's ReadWritePaths sandboxing starts
  systemd.services.forgejo-storage-init = {
    description = "Initialize Forgejo directories on RAID5 storage";
    wantedBy = [ "multi-user.target" ];
    before = [ "forgejo.service" "forgejo-dump.service" ];
    after = [ "mnt-exp6.mount" ];
    wants = [ "mnt-exp6.mount" ];
    requires = [ "mnt-exp6.mount" ];
    unitConfig = {
      RequiresMountsFor = [ "/mnt/exp6" ];
    };
    path = with pkgs; [ coreutils ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      set -euo pipefail
      install -d -m 0750 -o ${cfg.user} -g ${cfg.group} \
        "${forgejoDataDir}" \
        "${cfg.repositoryRoot}" \
        "${cfg.lfs.contentDir}" \
        "${cfg.dump.backupDir}"
    '';
  };

  # Ensure storage mount and directories are ready before Forgejo and backups run
  systemd.services.forgejo = {
    after = [ "mnt-exp6.mount" "forgejo-storage-init.service" ];
    wants = [ "mnt-exp6.mount" "forgejo-storage-init.service" ];
    requires = [ "mnt-exp6.mount" "forgejo-storage-init.service" ];
    unitConfig = {
      RequiresMountsFor = [ "/mnt/exp6" ];
    };
  };

  systemd.services.forgejo-dump = {
    after = [ "mnt-exp6.mount" "forgejo-storage-init.service" ];
    wants = [ "mnt-exp6.mount" "forgejo-storage-init.service" ];
    requires = [ "mnt-exp6.mount" "forgejo-storage-init.service" ];
    unitConfig = {
      RequiresMountsFor = [ "/mnt/exp6" ];
    };
  };
}
