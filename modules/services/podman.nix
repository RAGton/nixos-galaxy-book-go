{ pkgs, ... }:

{
  virtualisation.containers = {
    enable = true;
    registries.settings.unqualified-search-registries = [ "docker.io" "ghcr.io" "quay.io" ];
  };

  virtualisation.podman = {
    enable = true;
    dockerCompat = true;
    dockerSocket.enable = true;
    defaultNetwork.settings.dns_enabled = true;
    autoPrune = {
      enable = true;
      dates = "weekly";
    };
  };

  environment.systemPackages = with pkgs; [
    podman-compose
    podman-desktop
    kubectl
    kind
    kubernetes-helm
    k9s
    kubectx
    podman-tui
    dive
  ];
}
