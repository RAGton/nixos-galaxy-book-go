{ pkgs, ... }:

{
  # CachyOS 7.3.7 LTO, variante x86-64-v3.
  # O CPU e um Ryzen 7 9700X (Zen 5): suporta AVX2 completo (v3), mas nao tem
  # avx512vbmi2/avx512bitalg/avx512vpopcntdq, entao a variante v4 nao se aplica.
  # A variante -zen4 era tuning para Zen 4 e nao aproveita o Zen 5.
  # Esta variante vem pronta do cache binario do CachyOS (cache.lantian.pub),
  # sem compilar o kernel na maquina.
  boot.kernelPackages = pkgs.cachyosKernels.linuxPackages-cachyos-latest-lto-x86_64-v3;

  boot.kernelParams = [
    "amd_pstate=active"
  ];

  boot.kernel.sysctl = {
    "net.core.default_qdisc" = "cake";
    "net.ipv4.tcp_congestion_control" = "bbr";
    "vm.swappiness" = 100;
  };

  boot.loader = {
    grub.enable = false;
    systemd-boot = {
      enable = true;
      configurationLimit = 15;
    };
    efi.canTouchEfiVariables = true;
  };

  # Atualizações de firmware (BIOS, NVMe, periféricos).
  services.fwupd.enable = true;
}
