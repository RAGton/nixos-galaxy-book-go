{ pkgs, ... }:

{
  virtualisation.libvirtd = {
    enable = true;
    qemu = {
      swtpm.enable = true;
    };
  };

  programs.virt-manager.enable = true;
  virtualisation.spiceUSBRedirection.enable = true;

  # Stable path to the official Fedora VirtIO Windows drivers ISO.
  environment.etc."libvirt/virtio-win.iso".source = pkgs.virtio-win.src;

  # Mount point for the dedicated Btrfs NVMe VM storage pool.
  systemd.tmpfiles.rules = [
    "d /var/lib/libvirt/nvme 0755 root root -"
  ];

  # Enable nested virtualization only if you specifically need it.
  # boot.kernelModules = [ "kvm-amd" ];
}
