{ lib, pkgs, ... }:

let
  runtimeLibs = lib.makeLibraryPath [
    pkgs.stdenv.cc.cc.lib
    pkgs.zlib
    pkgs.openssl
  ];

  # Wrapper para o MiniMax Code CLI (@minimax-ai/code -> comando `mcode`).
  # Instala automaticamente na primeira execução em ~/.local/share/minimax-code
  # e permite atualizar a qualquer momento com `mcode-update`.
  minimaxCode = pkgs.writeShellApplication {
    name = "mcode";
    runtimeInputs = [ pkgs.nodejs_22 pkgs.ripgrep ];
    text = ''
      export LD_LIBRARY_PATH="${runtimeLibs}''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
      PREFIX="''${XDG_DATA_HOME:-$HOME/.local/share}/minimax-code"
      BIN="$PREFIX/node_modules/.bin/mcode"

      if [ ! -x "$BIN" ]; then
        mkdir -p "$PREFIX"
        echo "[minimax] Instalando @minimax-ai/code em $PREFIX..." >&2
        npm install --prefix "$PREFIX" --no-audit --no-fund @minimax-ai/code
      fi

      exec "$BIN" "$@"
    '';
  };

  minimaxCodeUpdate = pkgs.writeShellApplication {
    name = "mcode-update";
    runtimeInputs = [ pkgs.nodejs_22 ];
    text = ''
      export LD_LIBRARY_PATH="${runtimeLibs}''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
      PREFIX="''${XDG_DATA_HOME:-$HOME/.local/share}/minimax-code"
      mkdir -p "$PREFIX"
      exec npm install --prefix "$PREFIX" --no-audit --no-fund @minimax-ai/code@latest
    '';
  };
in
{
  environment.systemPackages = [
    pkgs.nodejs_22
    minimaxCode
    minimaxCodeUpdate
  ];
}
