# NixOS + Hyprland

![Desktop](desktop.png)

## Description

Personal NixOS setup built with Flakes and Home Manager, using Catppuccin Mocha, Hyprland,
OpenClaw, AmneziaWG, and gaming tools.

## Tech Stack

- NixOS, Flakes, Home Manager
- Hyprland (Lua config), Catppuccin Mocha
- greetd, systemd-boot, zram swap
- Waybar, SwayNC, Kitty, Rofi, Thunar, fastfetch
- zsh + powerlevel10k, zoxide, fzf
- Steam, GameMode, Gamescope, MangoHud
- agenix, AmneziaWG
- rclone (Google Drive mount)
- wakatime, Codestats, Gemini API keys
- nvim, opencode (server autostarts for the Android app)
- OpenClaw (Telegram gateway)
- Garnix cache, alejandra

## Installation

Requires x86_64 NixOS, sudo, an age key and Nix >= 2.34.

```bash
echo 'experimental-features = nix-command flakes' | sudo tee -a /etc/nix/nix.conf
mkdir -p ~/.config/agenix && nix shell nixpkgs#age -c age-keygen -o ~/.config/agenix/age-key.txt
nix shell nixpkgs#git -c git clone https://github.com/vokrob/nixos-config.git ~/nixos-config
nixos-generate-config --show-hardware-config > ~/nixos-config/hosts/nixos/hardware-configuration.nix
```

Before the first rebuild (run these from the repository root, `cd ~/nixos-config`):

- replace `vokrob` with your own name everywhere it appears (`flake.nix`, `hosts/nixos/`, `modules/nixos/`, `modules/home/`, `.github/workflows/check.yml`) and in the `nix-switch` alias;
- put your public key in the `system` value on line 2 of `secrets.nix`, delete `secrets/*.age` and re-encrypt every entry listed in `secrets.nix` with
  `nix run github:ryantm/agenix -- -e secrets/<name>.age -i ~/.config/agenix/age-key.txt`;
- the three `rclone-gdrive-*` entries need real Google Drive credentials: create an OAuth client in
  Google Cloud Console with the Drive API enabled, obtain a token with
  `nix shell nixpkgs#rclone -c rclone authorize drive <client-id> <client-secret>`, then store the ID,
  secret and token JSON with
  `nix run github:ryantm/agenix -- -e secrets/<name>.age -i ~/.config/agenix/age-key.txt`
  (one file per invocation, e.g. `secrets/rclone-gdrive-token.age`). The `rclone-gdrive` unit asserts
  these files exist, mounts Drive at `~/google-drive`, and starts/stops together with `amneziawg.service`;
- create `~/.config/openclaw/{AGENTS,SOUL,TOOLS,IDENTITY,USER}.md`, then run `nix flake update openclaw-workspace --flake ~/nixos-config`;
- fix the settings that are hardcoded without the user name: `Asia/Barnaul` in `hosts/nixos/default.nix` and `dotfiles/waybar/config.jsonc`, `ru_RU.UTF-8` in `modules/nixos/base.nix`, your Telegram ID in `channels.telegram.allowFrom` in `modules/home/features/openclaw.nix`.

```bash
sudo nixos-rebuild switch --flake ~/nixos-config#<you>
passwd <you>
```

`passwd` is needed right after the first rebuild: the config sets no password, and `greetd` starts
Hyprland directly without a greeter, so `sudo` would otherwise have no password to ask for.

`hosts/nixos/hardware-configuration.nix` must stay tracked by git (it is imported by `hosts/nixos/default.nix`),
but the shipped copy holds this machine's disk UUIDs: regenerate it locally and do not commit the result.
The `nix-switch` and `nix-commit` aliases exclude this file from `git add`, so local regenerations are not
staged by accident.

The config does not install `git`, which the `nix-*` aliases call; add `programs.git.enable = true;` to
`modules/nixos/base.nix` after the first rebuild.

`modules/home/base.nix` sets `xdg.userDirs.createDirectories = false`, so the wallpaper directory is not
created for you. Run `mkdir -p ~/Pictures ~/Downloads` and put an image at `~/Pictures/desktop.jpg`
(`modules/home/features/hyprland.nix`), otherwise `swaybg` finds nothing and Hyprland starts with a black background.

## Usage

| alias        | what it does                                        |
|--------------|-----------------------------------------------------|
| `nix-switch` | update the workspace lock, stage changes, rebuild   |
| `nix-commit` | stage changes and commit with a message             |
| `nix-log`    | show the commit graph                               |
| `v`          | open nvim                                           |

`rec-toggle {full,region,window,stop}` wraps wf-recorder (`Scroll_Lock` combos, `Pause` stops) and writes to
`~/video-<timestamp>.mp4`; the `PRINT` combos take screenshots with grim into `~/screenshot-<timestamp>.png`.
