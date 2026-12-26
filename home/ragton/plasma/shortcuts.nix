{ ... }:

{
  programs.plasma = {
    # KRunner via Meta+A e Meta+Space (sem conflitos detectados) + Alt+Space padrão.
    krunner.shortcuts.launch = [
      "Meta+A"
      "Meta+Space"
      "Alt+Space"
    ];

    shortcuts = {
      kwin = {
        # --- Trocar para Desktops 1..10 (Meta+1..0) ---
        "Switch to Desktop 1" = "Meta+1";
        "Switch to Desktop 2" = "Meta+2";
        "Switch to Desktop 3" = "Meta+3";
        "Switch to Desktop 4" = "Meta+4";
        "Switch to Desktop 5" = "Meta+5";
        "Switch to Desktop 6" = "Meta+6";
        "Switch to Desktop 7" = "Meta+7";
        "Switch to Desktop 8" = "Meta+8";
        "Switch to Desktop 9" = "Meta+9";
        "Switch to Desktop 10" = "Meta+0";

        # --- Mover janela para Desktops 1..10 (Shift+Meta+1..0) ---
        # Inclui símbolos com Shift para compatibilidade total no layout BR-ABNT2 e US no Qt6 Wayland.
        "Window to Desktop 1" = [ "Meta+Shift+1" "Meta+!" ];
        "Window to Desktop 2" = [ "Meta+Shift+2" "Meta+@" ];
        "Window to Desktop 3" = [ "Meta+Shift+3" "Meta+#" ];
        "Window to Desktop 4" = [ "Meta+Shift+4" "Meta+$" ];
        "Window to Desktop 5" = [ "Meta+Shift+5" "Meta+%" ];
        "Window to Desktop 6" = [ "Meta+Shift+6" "Meta+¨" "Meta+^" ];
        "Window to Desktop 7" = [ "Meta+Shift+7" "Meta+&" ];
        "Window to Desktop 8" = [ "Meta+Shift+8" "Meta+*" ];
        "Window to Desktop 9" = [ "Meta+Shift+9" "Meta+(" ];
        "Window to Desktop 10" = [ "Meta+Shift+0" "Meta+)" ];

        # --- Ações de janela ---
        "Window Close" = [ "Meta+Q" "Alt+F4" ];
        "Window Maximize" = [ "Meta+F" "Meta+PgUp" ];
        "Window On All Desktops" = "Meta+S";
        "Show Desktop" = "Meta+D";
        "Walk Through Windows" = [ "Meta+Tab" "Alt+Tab" ];

        # Quick Tiling nativo mantido nas setas como complemento.
        "Window Quick Tile Left" = "Meta+Left";
        "Window Quick Tile Right" = "Meta+Right";
        "Window Quick Tile Top" = "Meta+Up";
        "Window Quick Tile Bottom" = "Meta+Down";

        # --- Tiling Krohnkite: foco, movimento, redimensionamento e float ---
        "KrohnkiteFocusLeft" = "Meta+H";
        "KrohnkiteFocusRight" = "Meta+L";
        "KrohnkiteFocusDown" = "Meta+J";
        "KrohnkiteFocusUp" = "Meta+K";

        "KrohnkiteShiftLeft" = "Meta+Shift+H";
        "KrohnkiteShiftRight" = "Meta+Shift+L";
        "KrohnkiteShiftDown" = "Meta+Shift+J";
        "KrohnkiteShiftUp" = "Meta+Shift+K";

        "KrohnkiteShrinkWidth" = "Meta+Ctrl+H";
        "KrohnkitegrowWidth" = "Meta+Ctrl+L";
        "KrohnkiteGrowHeight" = "Meta+Ctrl+J";
        "KrohnkiteShrinkHeight" = "Meta+Ctrl+K";

        # Remapeamentos explícitos do Krohnkite para eliminar conflitos com Meta+F, Meta+Return e Meta+D.
        "KrohnkiteToggleFloat" = "Meta+Shift+Space";
        "KrohnkiteFloatAll" = "Meta+Shift+F";
        "KrohnkiteSetMaster" = "Meta+Shift+Return";
        "KrohnkiteIncrease" = "Meta+I";
        "KrohnkiteDecrease" = "Meta+Shift+I";
        "KrohnkiteNextLayout" = "Meta+\\";
        "KrohnkiteRotate" = "Meta+R";

        # --- Resolução explícita de conflitos no KWin ---
        "view_actual_size" = [ ]; # Liberar Meta+0 para Desktop 10

        # Limpa atalhos residuais do Polonium desabilitado.
        "PoloniumActivateLeft" = [ ];
        "PoloniumActivateRight" = [ ];
        "PoloniumActivateAbove" = [ ];
        "PoloniumActivateBelow" = [ ];
        "PoloniumPlaceLeft" = [ ];
        "PoloniumPlaceRight" = [ ];
        "PoloniumPlaceAbove" = [ ];
        "PoloniumPlaceBelow" = [ ];
        "PoloniumResizeLeft" = [ ];
        "PoloniumResizeRight" = [ ];
        "PoloniumResizeUp" = [ ];
        "PoloniumResizeDown" = [ ];
        "PoloniumToggleActiveTiling" = [ ];
      };

      # --- Resolução explícita de conflitos no Plasma Shell ---
      plasmashell = {
        "activate task manager entry 1" = [ ];
        "activate task manager entry 2" = [ ];
        "activate task manager entry 3" = [ ];
        "activate task manager entry 4" = [ ];
        "activate task manager entry 5" = [ ];
        "activate task manager entry 6" = [ ];
        "activate task manager entry 7" = [ ];
        "activate task manager entry 8" = [ ];
        "activate task manager entry 9" = [ ];
        "activate task manager entry 10" = [ ];
        "manage activities" = [ ]; # Liberar Meta+Q para fechar janela
        "next activity" = [ ];     # Liberar Meta+A para KRunner
      };

      # --- Sessão: liberar Meta+L (foco à direita) movendo bloqueio para Meta+Shift+Q ---
      ksmserver = {
        "Lock Session" = [ "Meta+Shift+Q" "Screensaver" ];
      };
    };
  };
}
