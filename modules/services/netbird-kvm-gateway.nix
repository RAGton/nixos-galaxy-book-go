{ inputs, lib, ... }:

{
  imports = [
    inputs.netbird-kvm-gateway.nixosModules.default
  ];

  services.netbird-kvm-gateway = {
    enable = true;
    user = "ragton";

    # VM e Host
    vmName = "win11";
    vmHost = "192.168.122.215";
    vmUser = "aguia";
    sshKey = "/home/ragton/.ssh/id_ed25519";

    # Proxy SOCKS5
    socksHost = "127.0.0.1";
    socksPort = 1080;
  };

  # Não iniciar automaticamente no boot/rebuild quando a VM win11 está desligada;
  # use `vpn-tunnel start` para subir a VM e o túnel sob demanda.
  systemd.services."netbird-proxy-ragton".wantedBy = lib.mkForce [ ];
}
