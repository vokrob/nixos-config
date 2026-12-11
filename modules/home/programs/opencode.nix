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
      # The prebuilt @parcel/watcher addon links libstdc++.so.6 without a
      # RUNPATH, so recursive directory watches fail on NixOS with
      # "watcher backend not supported" (anomalyco/opencode#53210).
      # Patch the addon before Bun embeds it instead of putting libstdc++ on
      # LD_LIBRARY_PATH, which every child process would inherit.
      nativeBuildInputs =
        (old.nativeBuildInputs or [])
        ++ lib.optional pkgs.stdenv.hostPlatform.isLinux pkgs.patchelf;

      postConfigure =
        (old.postConfigure or "")
        + lib.optionalString pkgs.stdenv.hostPlatform.isLinux ''
          found=0
          while IFS= read -r addon; do
            found=1
            chmod u+w "$addon"
            patchelf --add-rpath ${lib.makeLibraryPath [pkgs.stdenv.cc.cc.lib]} "$addon"
            patchelf --print-rpath "$addon" | grep -Fq "${lib.makeLibraryPath [pkgs.stdenv.cc.cc.lib]}"
          done < <(find node_modules -type f -name 'watcher.node' -path '*@parcel*watcher-linux-*-glibc*')
          if [ "$found" -eq 0 ]; then
            echo "error: no glibc @parcel/watcher addon found" >&2
            exit 1
          fi
        '';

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
    # instead of downloading its own binary into ~/.wakatime/.
    # alejandra is used by the custom formatter below.
    extraPackages = [pkgs.wakatime-cli pkgs.alejandra];

    settings = {
      plugins = ["opencode-wakatime"];

      # small_model was V1 syntax; in V2 it maps only to the title agent.
      agents = {
        title.model = "google/gemini-3.5-flash-lite";
      };

      formatter = {
        alejandra = {
          command = ["alejandra" "$FILE"];
          extensions = [".nix"];
        };
      };

      watcher.ignore = ["result" "result-*" ".direnv/**"];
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
