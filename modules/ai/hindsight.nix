{ lib, pkgs, inputs, ... }:

let
  # Fonte canônica do fork é o input flake do GitHub.
  forkRoot = inputs.hindsight-auradesk;
  serviceVenv = "/home/ragton/.local/share/hindsight-auradesk/service-venv";

  envSetup = ''
    export LD_LIBRARY_PATH="/run/opengl-driver/lib''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
  '';

  # Wrappers que executam o fork hindsight-auradesk.
  # FORK_ROOT força os scripts a usarem o checkout do Nix store, não o caminho local.
  hindsightEmbed = pkgs.writeShellApplication {
    name = "hindsight-embed";
    text = ''
      ${envSetup}
      export FORK_ROOT="${forkRoot}"
      exec ${serviceVenv}/bin/hindsight-embed "$@"
    '';
  };

  hindsightStatus = pkgs.writeShellApplication {
    name = "hindsight-status";
    text = ''
      ${envSetup}
      export FORK_ROOT="${forkRoot}"
      PROFILE="''${1:-local}"
      exec ${serviceVenv}/bin/hindsight-embed -p "$PROFILE" daemon status
    '';
  };
in
{
  # Bibliotecas extras no nix-ld necessárias para o PostgreSQL embutido (`pg0`)
  # e wheels Python nativas usadas pelo `hindsight-embed` no NixOS.
  programs.nix-ld.libraries = with pkgs; [
    icu
    readline
    ncurses
    util-linux
    krb5
    zstd
    lz4
    xz
  ];

  # O PostgreSQL embutido (`pg0`) busca tzdata em /usr/share/zoneinfo (ausente por padrão no NixOS).
  systemd.tmpfiles.rules = [
    "L+ /usr/share/zoneinfo - - - - ${pkgs.tzdata}/share/zoneinfo"
  ];

  environment.systemPackages = [
    pkgs.uv
    hindsightEmbed
    hindsightStatus
  ];
}
