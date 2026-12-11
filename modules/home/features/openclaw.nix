{
  config,
  lib,
  pkgs,
  openclaw-workspace,
  ...
}: {
  programs.openclaw = {
    enable = true;
    workspace.bootstrapFiles = {
      agents = "${openclaw-workspace}/AGENTS.md";
      soul = "${openclaw-workspace}/SOUL.md";
      tools = "${openclaw-workspace}/TOOLS.md";
      identity = "${openclaw-workspace}/IDENTITY.md";
      user = "${openclaw-workspace}/USER.md";
    };

    environment = {
      GEMINI_API_KEY = "/run/agenix/gemini-api-key";
    };

    config = {
      # Declare gateway auth in the config itself, not only through the
      # service environment, so CLI tools and manual gateway starts see it.
      secrets.providers.agenix = {
        source = "file";
        path = "/run/agenix/openclaw-gateway-token";
        mode = "singleValue";
      };
      gateway = {
        mode = "local";
        auth = {
          mode = "token";
          token = {
            source = "file";
            provider = "agenix";
            id = "value";
          };
        };
      };
      browser.extensionRelay.allowLegacyAuth = false;
      tools.elevated.enabled = false;
      channels.telegram = {
        tokenFile = "/run/agenix/openclaw-telegram-token";
        allowFrom = [5748618304];
      };
      models.providers.google = {
        # The relay can take longer than the 120 s default idle watchdog;
        # allow up to 300 s (agents.defaults.timeoutSeconds stays at 600 s).
        timeoutSeconds = 300;
        apiKey = {
          source = "env";
          provider = "default";
          id = "GEMINI_API_KEY";
        };
        models = [
          {
            name = "Gemini Flash Lite Latest";
            id = "gemini-flash-lite-latest";
            api = "google-generative-ai";
            contextWindow = 1048576;
            input = ["text" "image"];
          }
        ];
      };
      agents.defaults = {
        # A tool-enabled host agent should not run on the lite tier.
        model = {
          primary = "google/gemini-3.5-flash";
          fallbacks = ["google/gemini-3.1-flash-lite"];
        };
        thinkingDefault = "low";
      };
    };

    reloadScript.enable = true;

    bundledPlugins = {
      summarize.enable = true;
    };
  };

  systemd.user.services.openclaw-gateway = {
    Install.WantedBy = ["default.target"];
    Service = {
      # Required by OpenClaw 2026.12.8 for its agent exec isolation.
      Delegate = "yes";
      DelegateSubgroup = "gateway";
      RestartSec = lib.mkForce "5s";
      # Keep gateway logs private; the default log path is under /tmp.
      UMask = "0077";
      ExecStartPre = "${pkgs.coreutils}/bin/install -d -m 700 /tmp/openclaw";
    };
  };

  # The state dir contains sessions, memory, credentials and logs; keep it
  # private even though the gateway creates it with the default umask.
  home.activation.openclawStateDirPermissions = lib.hm.dag.entryAfter ["openclawDirs"] ''
    run --quiet ${pkgs.coreutils}/bin/chmod 700 ${lib.escapeShellArg config.programs.openclaw.stateDir}
  '';
}
