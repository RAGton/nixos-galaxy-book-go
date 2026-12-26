{ pkgs, ... }:

{
  imports = [
    ./plasma-theme.nix
  ];

  services.xserver.enable = true;
  services.desktopManager.plasma6.enable = true;

  # SDDM login manager, with Wayland greeter.
  services.displayManager.sddm = {
    enable = true;
    wayland.enable = true;
  };

  services.displayManager.defaultSession = "plasma";
  programs.kdeconnect.enable = true;

  # XWayland remains enabled by Plasma for legacy applications.
  programs.xwayland.enable = true;

  # Enable setuid pkexec wrapper for GUI apps that request
  # elevated privileges via polkit.
  security.polkit.enable = true;
  security.polkit.enablePkexecWrapper = true;

  # Nerd Fonts recomendadas pelo Powerlevel10k e ferramentas CLI com ícones.
  fonts.packages = with pkgs; [
    nerd-fonts.meslo-lg
    nerd-fonts.jetbrains-mono
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-color-emoji
    inter
    liberation_ttf
  ];

  fonts.fontconfig.defaultFonts = {
    sansSerif = [ "Inter" "Noto Sans" ];
    serif = [ "Noto Serif" ];
    monospace = [ "JetBrainsMono Nerd Font" ];
    emoji = [ "Noto Color Emoji" ];
  };

  environment.systemPackages = with pkgs; [
    kdePackages.ffmpegthumbs
    kdePackages.kdegraphics-thumbnailers
    kdePackages.kimageformats
    kdePackages.dolphin-plugins
    kdePackages.kio-admin
  ];
}
