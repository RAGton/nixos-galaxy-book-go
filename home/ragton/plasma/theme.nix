# Aplica o tema "macOS Tahoe" (Liquid Glass) na sessão do Plasma 6.
#
# Os componentes são declarados separados (em vez do Look-and-Feel global)
# para não sobrescrever as decorações de janela e o botão de pino que
# queremos manter sob controle.
{ pkgs, ... }:

let
  macTahoe = pkgs.callPackage ../../../lib/mac-tahoe.nix { };
in
{
  # O Kvantum lê o tema escolhido em ~/.config/Kvantum/kvantum.kvconfig e a
  # variante (clara/escura) em ~/.config/Kvantum/<tema>/<tema>*.kvconfig.
  xdg.configFile = {
    "Kvantum/kvantum.kvconfig".text = ''
      [General]
      theme=MacTahoe
    '';
    "Kvantum/MacTahoe".source = "${macTahoe.plasmaTheme}/share/Kvantum/MacTahoe";
  };

  programs.plasma = {
    workspace = {
      # Shell do Plasma (widgets, painel, menu) no visual Tahoe.
      theme = "MacTahoe-Dark";
      colorScheme = "MacTahoeDark";
      iconTheme = "MacTahoe-dark";
      # Estilo dos widgets Qt (apps KDE) no tema do motor Kvantum.
      widgetStyle = "kvantum-dark";
      cursor = {
        theme = "MacTahoe-dark";
        size = 24;
      };
      # Decorações de janela no padrão macOS (botões de tráfego de luz).
      windowDecorations = {
        library = "org.kde.kwin.aurorae.v2";
        theme = "__aurorae__svg__MacTahoe-Dark";
      };
      # Wallpaper Tahoe fixado no store (imutável e reprodutível).
      wallpaper = "${macTahoe.plasmaTheme}/share/wallpapers/MacTahoe-Dark/contents/images/3840x2160.jpeg";
    };

    # Fica em conformidade com o que o plasma-apply-* grava no kdeglobals,
    # para o estado do tema também estar declarado (não só aplicado).
    configFile.kdeglobals = {
      General.ColorScheme = "MacTahoeDark";
      Icons.Theme = "MacTahoe-dark";
    };
  };
}
