{ inputs, pkgs, ... }:

let
  system = pkgs.stdenv.hostPlatform.system;

  # `pm-cua-driver` do flake do hermes-agent precisa de libX11, libXi e libxkbcommon
  # no autoPatchelfHook para compilar e rodar no NixOS.
  cuaDriver = inputs.hermes-agent.packages.${system}.pm-cua-driver.overrideAttrs (old: {
    buildInputs =
      (old.buildInputs or [ ])
      ++ (with pkgs; [
        libx11
        libxi
        libxkbcommon
        wayland
      ]);
  });

  # O pacote Nix upstream fixa `version = "0.0.0"` (nix/hermes-agent.nix,
  # `version ? "0.0.0"`). O install-stamp.json sai com baseVersion 0.0.0 e TODO
  # plugin com `requires_hermes >= 0.21.4` é recusado pelo gate de admissão
  # (`hermes_cli/plugins_manifest.py::requires_hermes_error` compara o piso do
  # catálogo contra base_version). Isso derrubava o hindsight (memória) e o
  # advanced-delegation (orquestração), entre outros.
  # Injeta a versão real: última tag upstream + distância até o rev travado.
  #   base     = 0.23.6  -> tag v0.23.6 (2026-12-02)
  #   distance = 1702    -> commits entre v0.23.6 e o rev do flake.lock
  #                        (aadbd976e18cb412bed8ae0b3e576882bb1882f0, 2026-12-04)
  # O stamp gerado fica baseVersion=0.23.6 / displayVersion=0.23.6+1702.g<sha>.
  hermesVersion = "0.23.6";
  hermesDistance = 1702;

  # O plugin `hindsight` (memoria de longo prazo) exige no venv do Hermes:
  #   hindsight-client <2,>=0.10.1   e   hindsight-embed <2,>=0.10.3
  # Nenhum dos dois existe no nixpkgs. Sao buildados do source do fork
  # RAGton/hindsight-auradesk (ja e um path do store, entao nao precisa de hash).
  # O interpretador tem de ser o MESMO do PM: o venv do Hermes e selado e as
  # extensoes compiladas (.so) sao taggeadas por versao do Python. Por isso o
  # package set vem do nixpkgs do proprio hermes-agent (nixos-unstable), nao do
  # nixpkgs deste flake.
  #
  # `dependencies` fica vazio de proposito: o venv selado ja traz TODO o
  # runtime necessario (aiohttp 3.14.5, aiohttp-retry, aiohappyeyeballs,
  # pydantic, urllib3, python-dateutil, typing-extensions, yarl, rich). Declarar
  # as deps aqui as traria do nixpkgs e colidiria com os wheels PyPI do proprio
  # venv no merge (FileCollisionError no RECORD de aiohappyeyeballs).
  hermesPkgs = inputs.hermes-agent.inputs.nixpkgs.legacyPackages.${system};
  hermesPython = hermesPkgs.python314;

  hindsightClient = hermesPython.pkgs.buildPythonPackage {
    pname = "hindsight-client";
    version = "1.3.0";
    src = "${inputs.hindsight-auradesk}/hindsight-clients/python";
    pyproject = true;
    build-system = [ hermesPython.pkgs.hatchling ];
    dependencies = [ ];
    # O import so funciona dentro do venv selado (aiohttp vem de la).
    pythonImportsCheck = [ ];
    # O check de runtime deps do nixpkgs nao enxerga o venv selado: as deps
    # ficam no METADATA do wheel mas sao supridas pelo proprio venv em runtime.
    dontCheckRuntimeDeps = "1";
    meta = {
      description = "Hindsight client SDK (fork RAGton/hindsight-auradesk)";
      license = hermesPkgs.lib.licenses.asl20;
      platforms = hermesPkgs.lib.platforms.unix;
    };
  };

  hindsightEmbed = hermesPython.pkgs.buildPythonPackage {
    pname = "hindsight-embed";
    version = "1.3.0";
    src = "${inputs.hindsight-auradesk}/hindsight-embed";
    pyproject = true;
    build-system = [ hermesPython.pkgs.hatchling ];
    dependencies = [ ];
    pythonImportsCheck = [ ];
    # Ver hindsightClient: as deps vem do venv selado em runtime.
    dontCheckRuntimeDeps = "1";
    meta = {
      description = "Hindsight embedded daemon (fork RAGton/hindsight-auradesk)";
      license = hermesPkgs.lib.licenses.asl20;
      platforms = hermesPkgs.lib.platforms.unix;
    };
  };

  # `hermesPkg.hermesDesktop` (e nao `packages.desktop`) porque o desktop
  # referencia `finalAttrs.finalPackage` e o `installStampFile` — os dois saem
  # do override acima, entao o app desktop embarca o stamp corrigido tambem.
  hermesPkg = inputs.hermes-agent.packages.${system}.default.override {
    version = hermesVersion;
    distance = hermesDistance;
    extraPythonPackages = [
      hindsightClient
      hindsightEmbed
    ];
  };
in
{
  # Habilita o barramento AT-SPI para o cua-driver ler a árvore de acessibilidade
  # (botões, campos de texto, menus) das janelas abertas na tela.
  services.gnome.at-spi2-core.enable = true;

  # Aponta o browser_exec / browser-cdp do Hermes para o Chromium nativo do NixOS
  # (funciona em todos os perfis sem precisar baixar binário externo não patcheado).
  environment.etc."hermes/chromium-executable-path".text = "${pkgs.chromium}/bin/chromium";

  # Aponta o computer_use do Hermes para o cua-driver patcheado no Nix store.
  environment.variables = {
    HERMES_CUA_DRIVER_CMD = "${cuaDriver}/bin/cua-driver";
    # Ativa acessibilidade Qt/GTK para leitura rápida de elementos de UI na tela.
    QT_ACCESSIBILITY = "1";
    GTK_MODULES = "gail:atk-bridge";
  };

  environment.systemPackages = [
    hermesPkg
    hermesPkg.hermesDesktop
    cuaDriver
    pkgs.chromium
    pkgs.xdotool
    pkgs.grim
    pkgs.slurp

    # Hermes Bot Screen: Xvnc + Xfce core e utilitários X11.
    # Mantém o desktop virtual mínimo; não instala o metapacote xfce4,
    # que também traria bloqueio de tela, gestão de energia e agente polkit.
    pkgs.tigervnc
    pkgs.xfconf
    pkgs.xfwm4
    pkgs.xfce4-panel
    pkgs.xfdesktop
    pkgs.xfce4-settings
    pkgs.xfce4-terminal
    pkgs.dbus
    pkgs.xsetroot
    pkgs.xset
    pkgs.xdpyinfo
    pkgs.xprop
    pkgs.xauth
    pkgs.setxkbmap
    pkgs.dejavu_fonts
  ];
}
