{ ... }:

{
  programs.plasma = {
    # Meta+Enter abre o Warp Terminal instalado em /run/current-system/sw/bin/warp-terminal.
    hotkeys.commands."launch-warp" = {
      name = "Launch Warp Terminal";
      comment = "Abre o Warp Terminal (dev.warp.Warp.desktop)";
      key = "Meta+Return";
      command = "warp-terminal";
      logs.enabled = false;
    };

    # Meta+C abre o Hermes Desktop (assistente pessoal).
    hotkeys.commands."launch-hermes" = {
      name = "Launch Hermes Desktop";
      comment = "Abre o Hermes Desktop (com.nousresearch.hermes.desktop)";
      key = "Meta+C";
      command = "hermes-desktop";
      logs.enabled = false;
    };

  };
}
