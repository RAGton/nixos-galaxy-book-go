{ lib, pkgs, ... }:

{
  programs.git = {
    enable = true;

    settings = {
      user.name = "RAGton";
      user.email = "gabriel.rag@proton.me";

      init.defaultBranch = "main";
      pull.rebase = true;

      # Push over HTTPS using the GitHub CLI as the credential helper, so
      # `git push` never asks for a token. The gh token itself lives in the
      # keyring (`gh auth login`). The path is taken from nixpkgs so it stays
      # valid across gh upgrades.
      credential."https://github.com".helper =
        "!${pkgs.gh}/bin/gh auth git-credential";
    };
  };

  programs.delta = {
    enable = true;
    enableGitIntegration = true;
    options = {
      navigate = true;
      side-by-side = true;
      line-numbers = true;
    };
  };

  programs.zsh = {
    enable = true;
    enableCompletion = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;

    history = {
      size = 10000;
      save = 10000;
      ignoreAllDups = true;
      share = true;
    };

    plugins = [
      {
        name = "powerlevel10k";
        src = pkgs.zsh-powerlevel10k;
        file = "share/zsh-powerlevel10k/powerlevel10k.zsh-theme";
      }
    ];

    initContent = lib.mkMerge [
      (lib.mkBefore ''
        # Powerlevel10k instant prompt (mantém o shell rápido ao abrir).
        if [[ -r "''${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-''${(%):-%n}.zsh" ]]; then
          source "''${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-''${(%):-%n}.zsh"
        fi
      '')
      ''
        # Carrega a configuração gerada por `p10k configure`.
        # Na primeira execução sem ~/.p10k.zsh, o assistente interativo será aberto automaticamente.
        [[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh
      ''
    ];

    shellAliases = {
      cat = "bat";
      rebuild = "nh os switch";
      update = "nh os switch --update";
      k = "kubectl";
      kx = "kubectx";
      kn = "kubens";
    };
  };

  programs.eza = {
    enable = true;
    enableZshIntegration = true;
    icons = "auto";
    git = true;
    extraOptions = [
      "--group-directories-first"
      "--header"
    ];
  };

  programs.bat.enable = true;

  programs.fzf = {
    enable = true;
    enableZshIntegration = true;
  };

  programs.zoxide = {
    enable = true;
    enableZshIntegration = true;
  };

  programs.direnv = {
    enable = true;
    enableZshIntegration = true;
    nix-direnv.enable = true;
  };

  programs.btop.enable = true;
  programs.fastfetch.enable = true;

  programs.mpv = {
    enable = true;
    config = {
      hwdec = "auto-safe";
      save-position-on-quit = true;
      keep-open = true;
    };
  };

  home.sessionPath = [
    "$HOME/.local/bin"
  ];

  home.sessionVariables = {
    EDITOR = "kate";
    VISUAL = "kate";
    MOZ_ENABLE_WAYLAND = "1";
    NIXOS_OZONE_WL = "1";
    PLAYWRIGHT_BROWSERS_PATH = "${pkgs.playwright-driver.browsers}";
    PLAYWRIGHT_SKIP_VALIDATE_HOST_REQUIREMENTS = "true";
  };
}

