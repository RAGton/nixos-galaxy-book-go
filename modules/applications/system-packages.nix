{ pkgs, inputs, ... }:

{
  environment.systemPackages = with pkgs; [
    # Browsers
    google-chrome
    
    # Communication
    whatsapp-electron
    teams-for-linux

    wl-clipboard 
    # Password manager
    bitwarden-desktop

    # Remote access
    rustdesk-flutter
    remmina
    kdePackages.flatpak-kcm

    # Office
    libreoffice-qt
    hunspell
    hunspellDicts.pt_BR
    hunspellDicts.en_US
    hyphenDicts.pt_BR

    # Development and administration
    gh
    curl
    wget
    unzip
    p7zip
    htop
    pciutils
    usbutils
    lshw
    jq
    ripgrep
    fd
    ffmpeg
    pnpm

    # Network diagnostics (dig, nslookup, delv, nsupdate)
    bind.dnsutils

    # Rust / Python toolchain
    rustup
    python3
    gcc
    gnumake
    pkg-config

    # Browser E2E testing
    playwright-driver
    playwright-driver.browsers

    # Virtualization / diagnostics
    virt-viewer
    vulkan-tools
  ] ++ [
    inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.default
    inputs.antigravity-nix.packages.${pkgs.stdenv.hostPlatform.system}.default
    inputs.antigravity-nix.packages.${pkgs.stdenv.hostPlatform.system}.google-antigravity-ide
    inputs.antigravity-nix.packages.${pkgs.stdenv.hostPlatform.system}.google-antigravity-cli
  ];
}
