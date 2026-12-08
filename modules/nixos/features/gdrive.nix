{pkgs, ...}: let
  mountPoint = "/home/vokrob/google-drive";
  cacheDir = "/home/vokrob/.cache/rclone";

  mountScript = pkgs.writeShellScript "rclone-gdrive-mount" ''
    set -euo pipefail
    export RCLONE_CONFIG_GDRIVE_TYPE=drive
    export RCLONE_CONFIG_GDRIVE_SCOPE=drive
    export RCLONE_CONFIG_GDRIVE_CLIENT_ID="$(${pkgs.coreutils}/bin/cat /run/agenix/rclone-gdrive-client-id)"
    export RCLONE_CONFIG_GDRIVE_CLIENT_SECRET="$(${pkgs.coreutils}/bin/cat /run/agenix/rclone-gdrive-client-secret)"
    export RCLONE_CONFIG_GDRIVE_TOKEN="$(${pkgs.coreutils}/bin/cat /run/agenix/rclone-gdrive-token)"
    exec ${pkgs.rclone}/bin/rclone mount \
      --config /dev/null \
      --cache-dir=${cacheDir} \
      --vfs-cache-mode=full \
      --vfs-cache-max-size=20G \
      --vfs-cache-max-age=168h \
      --umask=022 \
      gdrive: ${mountPoint}
  '';
in {
  programs.fuse.enable = true;

  systemd.services.rclone-gdrive = {
    description = "Google Drive mount";
    after = [
      "network-online.target"
      "amneziawg.service"
    ];
    wants = ["network-online.target"];
    requires = ["amneziawg.service"];
    partOf = ["amneziawg.service"];
    # Not part of multi-user.target: a remote mount must not delay the boot.
    # It is pulled in by the tunnel and starts only once that one is healthy.
    wantedBy = ["amneziawg.service"];

    unitConfig.AssertPathExists = [
      "/run/agenix/rclone-gdrive-client-id"
      "/run/agenix/rclone-gdrive-client-secret"
      "/run/agenix/rclone-gdrive-token"
    ];

    serviceConfig = {
      Type = "notify";
      User = "vokrob";
      Group = "users";
      Environment = [
        "HOME=/home/vokrob"
        "XDG_CACHE_HOME=/home/vokrob/.cache"
        "PATH=/run/wrappers/bin:/run/current-system/sw/bin"
      ];
      ExecStartPre = "${pkgs.coreutils}/bin/mkdir -p ${mountPoint} ${cacheDir}";
      ExecStart = mountScript;
      ExecStop = "-/run/wrappers/bin/fusermount3 -u ${mountPoint}";
      Restart = "on-failure";
      RestartSec = "15s";
      SuccessExitStatus = "143";
      TimeoutStopSec = "60s";
    };
  };
}
