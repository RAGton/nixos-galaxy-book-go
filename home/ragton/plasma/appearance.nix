{ ... }:

{
  programs.plasma = {
    # KRunner centralizado e previsível.
    krunner = {
      position = "center";
      activateWhenTypingOnDesktop = false;
      historyBehavior = "enableAutoComplete";
    };

    # Botões de janela no padrão macOS: tráfego de luz à esquerda
    # (fechar, minimizar, maximizar) e o botão de fixar em todas as áreas
    # de trabalho à direita, mantendo o pin na barra de título.
    kwin.titlebarButtons = {
      left = [
        "close"
        "minimize"
        "maximize"
      ];
      right = [
        "on-all-desktops"
      ];
    };

    # Efeitos leves acelerados pela RTX 4060 (sem efeitos pesados/exagerados).
    kwin.effects = {
      blur = {
        enable = true;
        strength = 4;
        noiseStrength = 4;
      };
      dimAdminMode.enable = true;
      wobblyWindows.enable = false;
      cube.enable = false;
      fallApart.enable = false;
      # Minimização no estilo macOS (magic lamp) e sem animação de abrir/fechar.
      minimization.animation = "magiclamp";
      windowOpenClose.animation = "off";
    };

    # Luz noturna fixa em 6500K (ajuste manual original).
    kwin.nightLight = {
      enable = true;
      mode = "constant";
      temperature = {
        day = 6500;
        night = 6500;
      };
    };

    # Tela de bloqueio segura e consistente.
    kscreenlocker = {
      autoLock = true;
      timeout = 10;
      lockOnResume = true;
      passwordRequired = true;
      passwordRequiredDelay = 5;
    };

    configFile = {
      kdeglobals = {
        General = {
          # Apps KDE continuam lembrando a posição das janelas.
          AllowKDEAppsToRememberWindowPositions = true;
          BrowserApplication = "google-chrome.desktop";
        };
        KDE = {
          # Animações 2x mais rápidas para sensação ágil em workstation.
          AnimationDurationFactor = 0.5;
          # Contraste/transparência no estilo "vidro líquido".
          contrast = 10;
          frameContrast = 0.2;
          # Metadado do tema global aplicado (componentes declarados à parte).
          LookAndFeelPackage = "com.github.vinceliuice.MacTahoe-Dark";
        };
        "KFileDialog Settings" = {
          "Show hidden files" = true;
          "View Style" = "DetailTree";
          "Sort by" = "Date";
          "Sort directories first" = true;
          "Automatically select filename extension" = true;
          "Breadcrumb Navigation" = true;
          "Show Inline Previews" = true;
          "Decoration position" = 2;
          "Speedbar Width" = 146;
        };
      };

      kwinrc = {
        # Saturação do blur (efeito de vidro).
        "Effect-blur".Saturation = 256;
        # Escala do XWayland.
        Xwayland.Scale = 1;
      };

      # Notificações discretas no canto superior direito.
      plasmanotifyrc.Notifications = {
        PopupPosition = "TopRight";
        PopupTimeout = 5000;
      };
    };
  };
}
