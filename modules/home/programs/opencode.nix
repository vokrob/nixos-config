{
  config,
  lib,
  pkgs,
  ...
}: {
  programs.opencode = {
    enable = true;

    # wakatime-cli must be on PATH so opencode-wakatime uses the nix package
    # instead of downloading its own binary into ~/.wakatime/
    extraPackages = [pkgs.wakatime-cli];

    settings = {
      plugin = ["opencode-wakatime"];
      small_model = "google/gemini-3.5-flash-lite";
      default_agent = "plan";
    };
  };

  # Keep the shared OpenCode server (and its remote tunnel) running from boot,
  # so the Android app can connect without starting a local client first.
  systemd.user.services.opencode-service = {
    Unit.Description = "OpenCode background server";
    Service = {
      ExecStart = "${lib.getExe config.programs.opencode.package} serve --service";
      Restart = "on-failure";
      RestartSec = 5;
    };
    Install.WantedBy = ["default.target"];
  };
}
