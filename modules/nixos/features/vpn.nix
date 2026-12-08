{
  pkgs,
  config,
  ...
}: let
  # Use an HTTPS endpoint reached only through the tunnel as a liveness probe.
  # The IP literal avoids depending on DNS, which itself goes through awg0.
  probe = "${pkgs.curl}/bin/curl -fsS --connect-timeout 2 --max-time 3 --interface awg0 https://1.1.1.1/cdn-cgi/trace";

  waitForTraffic = pkgs.writeShellScript "amneziawg-wait" ''
    set -u
    for _ in $(seq 1 8); do
      if ${probe} >/dev/null 2>&1; then
        exit 0
      fi
      sleep 1
    done
    echo "AmneziaWG: tunnel did not pass traffic within 25 seconds" >&2
    ${pkgs.amneziawg-tools}/bin/awg show awg0 endpoints latest-handshakes >&2 || true
    exit 1
  '';

  # The first handshake occasionally never completes. Re-creating the
  # interface reliably fixes it, so retry the whole setup once before giving
  # up and letting the health timer take over.
  startTunnel = pkgs.writeShellScript "amneziawg-up" ''
    set -u
    for _ in 1 2; do
      if ${pkgs.amneziawg-tools}/bin/awg-quick up awg0; then
        if ${waitForTraffic}; then
          exit 0
        fi
      fi
      ${pkgs.amneziawg-tools}/bin/awg-quick down awg0 >/dev/null 2>&1 || true
      sleep 2
    done
    echo "AmneziaWG: failed to establish a working tunnel after two attempts" >&2
    exit 1
  '';

  healthCheck = pkgs.writeShellScript "amneziawg-health" ''
    set -u
    state="$(${pkgs.systemd}/bin/systemctl show -p ActiveState --value amneziawg.service)"
    case "$state" in
      failed)
        ${pkgs.systemd}/bin/systemctl reset-failed amneziawg.service
        exec ${pkgs.systemd}/bin/systemctl start amneziawg.service
        ;;
      active) ;;
      *) exit 0 ;;
    esac

    # If the physical link has no default route, do not fight it.
    ${pkgs.iproute2}/bin/ip -4 route show default table main |
      ${pkgs.gnugrep}/bin/grep -q . || exit 0

    if ${probe} >/dev/null 2>&1; then
      exit 0
    fi
    sleep 3
    if ${probe} >/dev/null 2>&1; then
      exit 0
    fi
    echo "AmneziaWG: tunnel stopped passing traffic, restarting" >&2
    ${pkgs.amneziawg-tools}/bin/awg show awg0 endpoints latest-handshakes >&2 || true
    exec ${pkgs.systemd}/bin/systemctl restart amneziawg.service
  '';
in {
  age.secrets."amneziawg-awg0" = {
    file = ../../../secrets/amneziawg-awg0.age;
    owner = "root";
    group = "root";
    mode = "0400";
  };

  # Prefer the kernel implementation over the userspace amneziawg-go daemon:
  # it is faster and does not suffer from the first-handshake race. The
  # userspace daemon stays installed as a fallback when the module is absent.
  boot.extraModulePackages = [config.boot.kernelPackages.amneziawg];
  boot.kernelModules = ["amneziawg"];

  environment.systemPackages = with pkgs; [
    amneziawg-tools
    amneziawg-go
  ];

  environment.etc."amnezia/amneziawg/awg0.conf".source = config.age.secrets."amneziawg-awg0".path;

  systemd.services.amneziawg = {
    description = "AmneziaWG VPN Tunnel";
    after = [
      "network-online.target"
      "nss-lookup.target"
    ];
    wants = [
      "network-online.target"
      "nss-lookup.target"
    ];
    wantedBy = ["multi-user.target"];
    path = with pkgs; [amneziawg-tools amneziawg-go iproute2 bash iptables];
    environment = {
      WG_QUICK_USERSPACE_IMPLEMENTATION = "amneziawg-go";
      WG_ENDPOINT_RESOLUTION_RETRIES = "infinity";
    };
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = "yes";
      ExecStart = startTunnel;
      ExecStop = "-${pkgs.amneziawg-tools}/bin/awg-quick down awg0";
    };
  };

  # The WARP egress IPv6 gets abusively flagged by Google ("suspicious
  # traffic") and mixed into sessions that otherwise use the MagicDNS gateway,
  # so all IPv6 egress stays disabled. It cannot be disabled through
  # boot.kernel.sysctl globally: awg-quick would fail adding the IPv6
  # address from the tunnel config and the tunnel would not come up.
  systemd.services.awg-no-ipv6 = {
    description = "Disable IPv6 on the AmneziaWG interface";
    after = ["amneziawg.service"];
    wants = ["amneziawg.service"];
    wantedBy = [
      "multi-user.target"
      "amneziawg.service"
    ];
    partOf = ["amneziawg.service"];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${pkgs.procps}/bin/sysctl -w net.ipv6.conf.awg0.disable_ipv6=1";
    };
  };

  # The AmneziaWG profile ships two mafioznik resolvers and sets them on awg0
  # with ~., so systemd-resolved sends every query to them. Both are gone:
  # 103.27.157.38 drops queries and 103.27.157.100 now serves an unrelated
  # site. Use the public resolvers instead; the scoped MagicDNS domains from
  # features/magicdns.nix take precedence with more specific routing domains.
  systemd.services.awg-dns = {
    description = "Use public resolvers on the AmneziaWG interface";
    after = [
      "amneziawg.service"
      "systemd-resolved.service"
    ];
    wants = [
      "amneziawg.service"
      "systemd-resolved.service"
    ];
    wantedBy = [
      "multi-user.target"
      "amneziawg.service"
    ];
    partOf = [
      "amneziawg.service"
      "systemd-resolved.service"
    ];
    script = ''
      ${pkgs.systemd}/bin/resolvectl dns awg0 1.1.1.1 8.8.8.8
      ${pkgs.systemd}/bin/resolvectl domain awg0 '~.'
      ${pkgs.systemd}/bin/resolvectl flush-caches
    '';
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
  };

  # Safety net for later failures (suspend/resume, network changes) and for
  # boots where the tunnel could not be established at all.
  systemd.services.amneziawg-health = {
    description = "Watchdog for the AmneziaWG tunnel";
    after = ["amneziawg.service"];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = healthCheck;
    };
  };

  systemd.timers.amneziawg-health = {
    description = "Periodically verify the AmneziaWG tunnel";
    wantedBy = ["timers.target"];
    timerConfig = {
      OnBootSec = "60s";
      OnUnitActiveSec = "60s";
      AccuracySec = "5s";
    };
  };
}
