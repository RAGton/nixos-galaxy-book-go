# Tema "macOS Tahoe" (Liquid Glass) disponível no perfil do sistema.
#
# Os arquivos do tema ficam em $out/share/... e são publicados em
# /run/current-system/sw/share, que já está no XDG_DATA_DIRS da sessão —
# assim o Plasma encontra cores, tema do shell, decorações, ícones e
# wallpaper sem copiar nada para o home do usuário.
{ pkgs, ... }:

let
  macTahoe = pkgs.callPackage ../../lib/mac-tahoe.nix { };
in
{
  environment.systemPackages = [
    macTahoe.plasmaTheme
    macTahoe.iconTheme
    # Motor de widgets Qt (registra os estilos "kvantum" e "kvantum-dark").
    pkgs.kdePackages.qtstyleplugin-kvantum
  ];
}
