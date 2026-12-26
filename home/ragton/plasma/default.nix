{ ... }:

{
  imports = [
    ./desktops.nix
    ./window-management.nix
    ./shortcuts.nix
    ./theme.nix
    ./appearance.nix
    ./applications.nix
    ./search.nix
  ];

  programs.plasma = {
    enable = true;
    # Mantém overrideConfig = false para não destruir ajustes manuais de monitores/painéis
    # fora do escopo declarado; as chaves abaixo são sobrescritas de forma determinística.
    overrideConfig = false;
  };
}
