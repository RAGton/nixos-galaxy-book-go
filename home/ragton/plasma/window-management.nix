{ pkgs, ... }:

{
  # Krohnkite 0.9.11.0: script de tiling dinâmico mantido ativamente para KWin 6 (Plasma 6.8.3).
  # Substitui o Polonium (incompatível com Plasma 6.8.3) como solução única de tiling.
  home.packages = [
    pkgs.kdePackages.krohnkite
  ];

  programs.plasma = {
    kwin = {
      tiling.padding = 8;
      edgeBarrier = 0;
      cornerBarrier = false;
    };

    windows.allowWindowsToRememberPositions = true;

    configFile.kwinrc = {
      # Política de foco e comportamento das janelas (ajustes manuais fixados).
      Windows = {
        FocusPolicy = "FocusFollowsMouse";
        DelayFocusInterval = 400;
        FocusStealingPreventionLevel = 2;
        # BringToCurrentDesktop no KWin 6.8 usa Window::enterDesktop(), que ANEXA o
        # desktop atual ao da janela em vez de trocar, deixando a janela visivel em
        # duas areas ao mesmo tempo. SwitchToOtherDesktop move a area de fato.
        ActivationDesktopPolicy = "SwitchToOtherDesktop";
      };

      # Rodinha do mouse sobre a barra de título muda a opacidade da janela.
      MouseBindings.CommandTitlebarWheel = "Change Opacity";

      Plugins = {
        poloniumEnabled = false;
        krohnkiteEnabled = true;
      };

      Script-krohnkite = {
        # Binary Tree como layout primário; Tile, Monocle, Three-Column e Floating disponíveis no ciclo.
        binaryTreeLayoutEnabled = true;
        binaryTreeLayoutOrder = 1;
        tileLayoutEnabled = true;
        tileLayoutOrder = 2;
        monocleLayoutEnabled = true;
        monocleLayoutOrder = 3;
        monocleMaximize = true;
        threeColumnLayoutEnabled = true;
        threeColumnLayoutOrder = 4;
        floatingLayoutEnabled = true;
        floatingLayoutOrder = 5;

        # Desativa layouts extras para manter o ciclo (Meta+\) enxuto e previsível.
        spiralLayoutEnabled = false;
        quarterLayoutEnabled = false;
        stackedLayoutEnabled = false;
        columnsLayoutEnabled = false;
        spreadLayoutEnabled = false;
        stairLayoutEnabled = false;
        cascadeLayoutEnabled = false;

        # Redimensionamento ao vivo e arraste em mosaico.
        adjustLayout = true;
        adjustLayoutLive = true;
        keepTilingOnDrag = true;
        dragPreview = true;
        layoutPerDesktop = true;
        preventProtrusion = true;

        # Maximização inteligente quando há apenas uma janela no desktop.
        soleWindowWidth = 100;
        soleWindowHeight = 100;
        soleWindowNoGaps = true;

        # Espaçamento consistente entre janelas e bordas.
        screenGapBetween = 8;
        screenGapTop = 8;
        screenGapBottom = 8;
        screenGapLeft = 8;
        screenGapRight = 8;

        # Diálogos e utilitários permanecem flutuantes.
        floatUtility = true;
        ignoreClass = "kcalc,org.kde.spectacle,org.kde.polkit-kde-authentication-agent-1,xdg-desktop-portal-kde,krunner,plasmashell,org.kde.ark,filelight";
      };
    };
  };
}
