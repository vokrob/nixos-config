{pkgs, ...}: {
  # The default keyring is intentionally passwordless: greetd starts Hyprland
  # without PAM authentication, so a locked keyring would prompt background
  # services on every boot. This is a manual keyring setting, not something
  # Nix manages; keep it in mind if the keyring is ever recreated.
  services.gnome.gnome-keyring.enable = true;
  services.gvfs.enable = true;

  services.greetd = {
    enable = true;
    settings = {
      default_session = {
        command = "${pkgs.hyprland}/bin/start-hyprland";
      };
    };
  };

  xdg.portal = {
    enable = true;
    extraPortals = [pkgs.xdg-desktop-portal-hyprland];
  };

  programs.hyprland = {
    enable = true;
    xwayland.enable = true;
  };

  programs.steam.enable = true;
  programs.gamemode.enable = true;

  zramSwap = {
    enable = true;
    memoryPercent = 50;
  };

  home-manager.useGlobalPkgs = true;
  home-manager.useUserPackages = true;
  home-manager.backupFileExtension = "bak";
}
