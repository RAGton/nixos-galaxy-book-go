{ config, lib, pkgs, ... }:

{
  # Samsung Galaxy Book Go (NP340XLA / BA68-12860A)
  # SoC: Qualcomm Snapdragon 7c Gen 2 (sc7180) — aarch64-linux

  boot.kernelPackages = pkgs.linuxPackages_latest;

  # Parâmetros necessários para evitar travamentos/desligamento de clocks e power domains
  # durante o bring-up em laptops Qualcomm Windows-on-ARM (sc7180).
  boot.kernelParams = [
    "clk_ignore_unused"
    "pd_ignore_unused"
    "arm64.nopauth"
    "console=tty0"
    "earlycon=efifb"
    "efi=novamap"
  ];

  # Módulos essenciais no initrd para enxergar armazenamento UFS, USB, teclado e vídeo no boot.
  boot.initrd.availableKernelModules = [
    "xhci_pci"
    "xhci_hcd"
    "usb_storage"
    "uas"
    "usbhid"
    "hid_generic"
    "hid_multitouch"
    "i2c_hid_of"
    "i2c_hid"
    "i2c_qcom_geni"
    "qcom_geni_se"
    "spi_geni_qcom"
    "ufshcd_core"
    "ufshcd_pltfrm"
    "ufs_qcom"
    "phy_qcom_qmp_ufs"
    "phy_qcom_qmp_combo"
    "phy_qcom_snps_femto_v2"
    "pinctrl_sc7180"
    "gcc_sc7180"
    "gpucc_sc7180"
    "dispcc_sc7180"
    "videocc_sc7180"
    "qcom_rpmh"
    "cmd_db"
    "rpmh_regulator"
    "qcom_spmi_pmic"
    "pm8916_wdt"
    "simpledrm"
    "msm"
    "drm_display_helper"
  ];

  # Permite firmwares proprietários (ex.: broadcom-bt-firmware, qcom)
  nixpkgs.config.allowUnfree = lib.mkDefault true;

  # Habilita todos os firmwares disponíveis no linux-firmware (inclui Qualcomm/Adreno/Ath10k/WCN).
  # ATENÇÃO: firmwares específicos da Samsung (como áudio/DSP/modem/board-2.bin do NP340XLA)
  # podem precisar ser extraídos da instalação original do Windows ARM e copiados para:
  #   /lib/firmware/qcom/sc7180/samsung/galaxy-book-go/
  hardware.enableAllFirmware = true;
  hardware.enableRedistributableFirmware = true;

  # Aceleração gráfica Adreno (Freedreno / Turnip via Mesa)
  hardware.graphics = {
    enable = true;
    enable32Bit = false;
  };

  # Suporte a Device Tree (.dtb) — OBRIGATÓRIO no Galaxy Book Go.
  # Dar boot apenas via ACPI faz o sistema reiniciar assim que o driver SMMU carrega.
  # Coloque o arquivo compilado em ./dtb/sc7180-samsung-galaxy-book-go.dtb e descomente
  # as linhas abaixo (dtbSource) quando tiver o DTB validado para o NP340XLA.
  hardware.deviceTree = {
    enable = true;
    # name = "qcom/sc7180-samsung-galaxy-book-go.dtb";
    # dtbSource = pkgs.runCommand "galaxy-book-go-dtbs" {} ''
    #   mkdir -p $out/qcom
    #   cp ${../../hosts/galaxy/dtb/sc7180-samsung-galaxy-book-go.dtb} $out/qcom/sc7180-samsung-galaxy-book-go.dtb
    # '';
  };

  # Em muitos firmwares UEFI Snapdragon (WoA), gravar variáveis NVRAM/EFI causa falha.
  boot.loader.efi.canTouchEfiVariables = lib.mkDefault false;

  # Gerenciamento de energia adequado para laptop ARM fanless
  services.power-profiles-daemon.enable = true;
  powerManagement.enable = true;
}
