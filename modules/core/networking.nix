{ ... }:

{
  networking.networkmanager.enable = true;
  networking.firewall.enable = true;

  # Overlay VPN; disable if you do not use Tailscale.
  services.tailscale.enable = true;
}
