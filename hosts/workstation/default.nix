{ ... }:

{
  imports = [
    ./hardware-configuration.nix

    ../../modules/core/boot.nix
    ../../modules/core/memory.nix
    ../../modules/core/nix.nix
    ../../modules/core/locale.nix
    ../../modules/core/networking.nix
    ../../modules/core/users.nix

    ../../modules/desktop/plasma6.nix

    ../../modules/hardware/amd.nix
    ../../modules/hardware/nvidia.nix
    ../../modules/hardware/openrgb.nix

    ../../modules/services/audio.nix
    ../../modules/services/virtualization.nix
    ../../modules/services/podman.nix
    ../../modules/services/gdrive.nix
    ../../modules/services/netbird-kvm-gateway.nix

    ../../modules/applications/system-packages.nix
    ../../modules/applications/warp.nix
    ../../modules/applications/anydesk.nix
    ../../modules/applications/steam.nix
    ../../modules/applications/lutris.nix
    ../../modules/applications/vscode.nix
    ../../modules/applications/microsip.nix
    ../../modules/applications/smartconnect.nix
    ../../modules/applications/davinci-resolve.nix

    ../../modules/ai/claude-code.nix
    ../../modules/ai/codex.nix
    ../../modules/ai/minimax.nix
    ../../modules/ai/hermes.nix
    ../../modules/ai/hindsight.nix
  ];

  networking.hostName = "Glacier";

  # Otimizações de Btrfs sobre os subvolumes definidos em hardware-configuration.nix.
  fileSystems."/".options = [ "compress=zstd" "noatime" ];
  fileSystems."/home".options = [ "compress=zstd" "noatime" ];
  fileSystems."/nix".options = [ "compress=zstd" "noatime" ];

  # SSD NVMe 256 GB dedicado (Btrfs sem CoW) para discos de VMs.
  fileSystems."/var/lib/libvirt/nvme" = {
    device = "/dev/disk/by-uuid/bed29705-e819-4014-932d-3e1fa2ceb4e6";
    fsType = "btrfs";
    options = [ "noatime" "nodatacow" "nofail" ];
  };

  services.btrfs.autoScrub = {
    enable = true;
    interval = "monthly";
    fileSystems = [ "/" ];
  };

  # Preserve the stateVersion from the original installation.
  # If this is a fresh installation, choose the release used to install it.
  system.stateVersion = "26.11";
}
