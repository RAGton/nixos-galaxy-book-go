{ modulesPath, pkgs, lib, username, ... }:

{
  imports = [
    "${modulesPath}/installer/cd-dvd/installation-cd-base.nix"

    ../../modules/core/locale.nix
    ../../modules/core/networking.nix
    ../../modules/core/users.nix
    ../../modules/hardware/galaxy-book-go.nix
    ../../modules/services/audio.nix
  ];

  networking.hostName = "galaxy";

  # Permite usar flakes e nix-command diretamente no ambiente live
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  # Configura o usuário live para login rápido e acesso sudo sem senha na ISO
  security.sudo.wheelNeedsPassword = false;
  services.getty.autologinUser = lib.mkForce username;

  # Nome amigável do arquivo ISO gerado
  isoImage = {
    isoBaseName = lib.mkForce "nixos-galaxy-book-go-aarch64";
    volumeID = lib.mkForce "NIXOS_GALAXY_ARM64";
    makeEfiBootable = true;
    makeUsbBootable = true;
  };

  # Embute o repositório config-rag na ISO para o instalador usar na pós-formatação
  environment.etc."config-rag".source = ../..;

  # Ferramentas úteis para diagnóstico de hardware ARM/DTB, partição e instalação
  environment.systemPackages = with pkgs; [
    (pkgs.writeShellScriptBin "install-galaxy" (builtins.readFile ../../scripts/install-galaxy.sh))
    git
    vim
    neovim
    tmux
    htop
    btop
    usbutils
    pciutils
    dtc # Device Tree Compiler (dtc) para inspecionar/compilar arquivos .dtb/.dts
    parted
    gptfdisk
    efibootmgr
    dosfstools
    e2fsprogs
    btrfs-progs
    NetworkManager
    wget
    curl
    jq
    unzip
  ];

  # Evita conflito do profile base de ISO com serviços pesados no boot inicial
  boot.supportedFilesystems = lib.mkForce [ "btrfs" "ext4" "vfat" "exfat" "ntfs" "squashfs" "iso9660" ];

  # Estado base da ISO
  system.stateVersion = "26.11";
}
