{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    lutris
    wineWow64Packages.stable
    winetricks
    mangohud
  ];
}
