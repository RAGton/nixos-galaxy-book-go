{ lib, ... }:

{
  imports = [
    # Quando instalar no SSD/UFS interno, gere com:
    #   sudo nixos-generate-config --show-hardware-config > hosts/galaxy/hardware-configuration.nix
    # e descomente a linha abaixo:
    # ./hardware-configuration.nix

    ../../modules/core/memory.nix
    ../../modules/core/nix.nix
    ../../modules/core/locale.nix
    ../../modules/core/networking.nix
    ../../modules/core/users.nix

    ../../modules/desktop/plasma6.nix
    ../../modules/hardware/galaxy-book-go.nix
    ../../modules/services/audio.nix
    ../../modules/applications/system-packages.nix
  ];

  networking.hostName = "galaxy";

  # Bootloader EFI seguro para Windows-on-ARM / Snapdragon
  boot.loader = {
    grub.enable = false;
    systemd-boot = {
      enable = true;
      configurationLimit = 10;
    };
    efi.canTouchEfiVariables = false;
  };

  # Otimizações Btrfs para o armazenamento interno do Galaxy Book Go.
  fileSystems."/".options = [ "compress=zstd" "noatime" ];
  fileSystems."/home".options = [ "compress=zstd" "noatime" ];
  fileSystems."/nix".options = [ "compress=zstd" "noatime" ];

  services.btrfs.autoScrub = {
    enable = true;
    interval = "monthly";
    fileSystems = [ "/" ];
  };

  # Placeholder para permitir avaliação/build antes da geração do hardware-configuration.nix.
  # Remova ou substitua ao instalar no armazenamento interno.
  fileSystems."/" = lib.mkDefault {
    device = "/dev/disk/by-label/NIXOS_ROOT";
    fsType = "btrfs";
  };

  # Preserve a stateVersion da instalação.
  system.stateVersion = "26.11";
}
