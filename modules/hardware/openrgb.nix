{ pkgs, ... }:

{
  # OpenRGB 1.1 (equivalente moderno ao openrgb-git) com plugins e suporte SMBus AMD.
  services.hardware.openrgb = {
    enable = true;
    motherboard = "amd";
    package = pkgs.openrgb-with-all-plugins;
  };

  hardware.i2c.enable = true;
}
