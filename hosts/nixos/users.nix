{pkgs, ...}: {
  users.users."vokrob" = {
    isNormalUser = true;
    description = "Danil";
    extraGroups = ["networkmanager" "wheel" "kvm"];
    shell = pkgs.zsh;
    # Keep the user systemd manager (and opencode-service) running without a
    # graphical login, so the phone can reach the server after reboot/logout.
    linger = true;
  };

  programs.zsh.enable = true;

  age.secrets = {
    "codestats-api-key" = {
      file = ../../secrets/codestats-api-key.age;
      owner = "vokrob";
      group = "users";
      mode = "0400";
    };
    "wakatime-api-key" = {
      file = ../../secrets/wakatime-api-key.age;
      owner = "vokrob";
      group = "users";
      mode = "0400";
    };
    "openclaw-telegram-token" = {
      file = ../../secrets/openclaw-telegram-token.age;
      owner = "vokrob";
      group = "users";
      mode = "0400";
    };
    "openclaw-gateway-token" = {
      file = ../../secrets/openclaw-gateway-token.age;
      owner = "vokrob";
      group = "users";
      mode = "0400";
    };
    "gemini-api-key" = {
      file = ../../secrets/gemini-api-key.age;
      owner = "vokrob";
      group = "users";
      mode = "0400";
    };
    "rclone-gdrive-client-id" = {
      file = ../../secrets/rclone-gdrive-client-id.age;
      owner = "vokrob";
      group = "users";
      mode = "0400";
    };
    "rclone-gdrive-client-secret" = {
      file = ../../secrets/rclone-gdrive-client-secret.age;
      owner = "vokrob";
      group = "users";
      mode = "0400";
    };
    "rclone-gdrive-token" = {
      file = ../../secrets/rclone-gdrive-token.age;
      owner = "vokrob";
      group = "users";
      mode = "0400";
    };
  };

  age.identityPaths = ["/home/vokrob/.config/agenix/age-key.txt"];
}
