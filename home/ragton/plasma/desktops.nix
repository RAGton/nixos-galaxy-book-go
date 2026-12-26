{ ... }:

{
  programs.plasma.kwin = {
    # 10 áreas de trabalho virtuais nomeadas (IDs determinísticos Desktop_1..Desktop_10).
    virtualDesktops = {
      number = 10;
      rows = 1;
      names = [
        "Trabalho"
        "Desenvolvimento"
        "Infraestrutura"
        "Comunicação"
        "Navegação"
        "Virtualização"
        "IA e LLM"
        "Documentação"
        "Monitoramento"
        "Laboratório"
      ];
    };

    effects.desktopSwitching = {
      animation = "slide";
      navigationWrapping = false;
    };
  };
}
