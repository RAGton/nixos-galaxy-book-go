{
  pkgs,
  inputs,
  username,
  ...
}:

{
  imports = [
    ./plasma
    ./programs.nix
    ./gdrive.nix
    ./hindsight.nix
    ./backups.nix
    ./rustdesk.nix
  ];

  home.username = username;
  home.homeDirectory = "/home/${username}";
  home.stateVersion = "25.11";

  programs.home-manager.enable = true;

  home.packages = with pkgs; [
    kdePackages.kate
    kdePackages.konsole
    kdePackages.spectacle
    kdePackages.ark
    kdePackages.kcalc
    kdePackages.filelight
    haruna
    yt-dlp
    kdePackages.gwenview
    kdePackages.okular
  ];

  # Skill versionada para operar o Hermes Bot Screen.
  home.file.".hermes/skills/bot-screen".source = ../../.agents/skills/bot-screen;
}
