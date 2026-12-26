{ lib, pkgs, username, ... }:

let
  # Injeta `access-tokens = github.com=<token>` do keyring do `gh` no NIX_CONFIG
  # antes de chamar `nh`, evitando HTTP 429 do GitHub sem gravar segredo em disco
  # nem no Nix store. Ignora execução como root (ex.: `nh-clean.service`).
  nhWrapper = pkgs.writeShellScript "nh" ''
    if [ "$(${pkgs.coreutils}/bin/id -u)" -ne 0 ]; then
      case "''${NIX_CONFIG:-}" in
        *access-tokens*) ;;
        *)
          _gh_token="$(GH_PROMPT_DISABLED=1 ${pkgs.gh}/bin/gh auth token 2>/dev/null || true)"
          if [ -n "$_gh_token" ]; then
            if [ -n "''${NIX_CONFIG:-}" ]; then
              export NIX_CONFIG="$(printf '%s\naccess-tokens = github.com=%s' "$NIX_CONFIG" "$_gh_token")"
            else
              export NIX_CONFIG="access-tokens = github.com=$_gh_token"
            fi
          fi
          unset _gh_token
          ;;
      esac
    fi
    exec ${pkgs.nh}/bin/nh "$@"
  '';

  nhWithGhToken = pkgs.symlinkJoin {
    name = "nh-with-gh-token";
    paths = [ pkgs.nh ];
    postBuild = ''
      rm "$out/bin/nh"
      ln -s ${nhWrapper} "$out/bin/nh"
    '';
    meta.mainProgram = "nh";
  };
in
{
  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    auto-optimise-store = true;

    # Limite de paralelismo do build. Sem isso o Nix usava 16 jobs x 16 threads
    # (max-jobs = auto, cores = 0) e o pico de RAM durante compilacoes estourava
    # os 16 GB da maquina: o OOM killer global fechava Chrome e Bitwarden.
    # 2 jobs x 4 threads mantem o pico em ~8 GB, folgado para o zram de 7,6 GB.
    max-jobs = 2;
    cores = 4;
    trusted-users = [ "root" "@wheel" ];
    keep-outputs = true;
    keep-derivations = true;
    extra-substituters = [ "https://cache.lantian.pub/lantian" ];
    extra-trusted-public-keys = [ "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ=" ];
  };

  # Substitui `nixos-rebuild` e o `nix.gc` manual por `nh os switch` e limpeza integrada.
  programs.nh = {
    enable = true;
    package = nhWithGhToken;
    flake = "/home/${username}/.config-rag";
    clean = {
      enable = true;
      extraArgs = "--keep-since 14d --keep 5";
    };
  };

  # Permite rodar binários dinâmicos pré-compilados (extensões IDE, CLIs npm/uv/pip, etc.).
  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      stdenv.cc.cc.lib
      zlib
      openssl
      curl
      libxml2

      # Dependências de runtime do Chromium embutido do Hermes (browser_exec / browser-cdp).
      # O binário pré-compilado em ~/.hermes/tools/chromium-* não é patcheado e resolve
      # essas libs dinamicamente; sem elas ele falha com "error while loading shared libraries".
      glib
      nspr
      nss
      atk
      at-spi2-core
      dbus
      cups
      expat
      xorg.libxcb
      libxkbcommon
      alsa-lib
      mesa
      libgbm
      xorg.libX11
      xorg.libXext
      cairo
      pango
      xorg.libXcomposite
      xorg.libXdamage
      xorg.libXfixes
      xorg.libXrandr
    ];
  };

  # O trampoline do nix-ld só injeta LD_LIBRARY_PATH em processos que ELE próprio
  # inicia. Processos já em execução (VS Code/Electron, Plasma, apps do_flatpak)
  # recebem apenas NIX_LD_LIBRARY_PATH, e portanto NÃO conseguem resolver
  # `dlopen("libssl.so.3")` — quebra o proxy TLS de binários pré-compilados
  # que fazem dlopen em runtime (ex.: GitHub Copilot SDK runtime.node =>
  # "no supported OS OpenSSL runtime" / "managedSettings.resolve failed").
  # Exportar LD_LIBRARY_PATH no nível do sistema faz a variável chegar a todo
  # processo iniciado pela sessão gráfica/systemd.
  environment.sessionVariables = {
    LD_LIBRARY_PATH = "/run/current-system/sw/share/nix-ld/lib";
  };

  nixpkgs.config.allowUnfree = true;

  # Desativa a build de documentação HTML dos pacotes do sistema para evitar falhas de compilação
  # do sphinx/docutils upstream (ex: python3.12-doc build failure no nixpkgs unstable).
  documentation.doc.enable = false;

  # O NixOS só cria /usr/bin/sh (com /bin -> usr/bin via usrmerge). Qualquer script
  # com shebang `#!/bin/bash` — os hooks do plugin do Warp para o Claude Code, por
  # exemplo — falha com "interpretador incorreto: Arquivo ou diretório inexistente",
  # porque o kernel não acha o interpretador. Usar `/usr/bin/bash` com `L+` evita
  # conflito com o usrmerge e atualiza o link quando o pacote `bash` muda.
  systemd.tmpfiles.rules = [
    "L+ /usr/bin/bash - - - - ${pkgs.bash}/bin/bash"
  ];

  # Garante migração limpa do usrmerge (`/bin -> usr/bin`) no snippet `binsh`:
  # 1. Remove `/.bin.tmp` residual se um switch anterior falhou no `rmdir /.bin.tmp`
  #    por causa do antigo symlink `/bin/bash`.
  # 2. Remove `/bin/bash` legado antes da troca caso `/bin` ainda seja diretório real.
  system.activationScripts.binsh.text = lib.mkBefore ''
    if [ -d /.bin.tmp ] && [ ! -L /.bin.tmp ]; then
      rm -rf /.bin.tmp
    fi
    if [ -d /bin ] && [ ! -L /bin ] && [ -L /bin/bash ]; then
      rm -f /bin/bash
    fi
  '';
}
