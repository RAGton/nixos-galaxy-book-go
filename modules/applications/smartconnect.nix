{ inputs, ... }:

{
  imports = [
    inputs.smartconnect-nixos.nixosModules.default
  ];

  services.smartconnect = {
    enable = true;
    deviceName = "Glacier";
    openFirewall = true;
    # Restringe a porta 52020/tcp às interfaces físicas locais (não expõe em Tailscale/VMs).
    firewallInterfaces = [ "enp6s0" "wlp8s0" ];
    enableWebcamModule = true;
  };
}
