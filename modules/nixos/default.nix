{
  imports = [
    ./base.nix
    ./networking.nix
    ./services.nix
    ./security.nix
    ./features/vpn.nix
    ./features/geo-split.nix
    ./features/magicdns.nix
    ./features/gdrive.nix
  ];
}
