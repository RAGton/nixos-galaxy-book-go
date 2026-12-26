{ inputs, ... }:

{
  imports = [
    inputs.microsip-nixos.nixosModules.default
  ];

  programs.microsip-qt.enable = true;
}
