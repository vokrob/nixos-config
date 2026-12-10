{
  config,
  lib,
  pkgs,
  opencode,
  ...
}: let
  # v2.5.1 ships a stale node_modules hash for the pinned Bun version, so use
  # the hash produced by the actual build of the release tag.
  upstream = opencode.packages.${pkgs.stdenv.hostPlatform.system}.opencode;
  package =
    (upstream.override {
      node_modules = upstream.node_modules.override {
        hash = "sha256-DnYqeOBQPbAoC2X6xAHTzvKLSrX3ns3y6Asi9fpJAu8=";
      };
    }).overrideAttrs (old: {
      postInstall =
        (old.postInstall or "")
        + ''
          wrapProgram $out/bin/opencode --set OPENCODE_DISABLE_AUTOUPDATE true
        '';
    });
in {
  programs.opencode = {
    enable = true;

    inherit package;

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
