{ ... }:

{
  # Baloo (indexador de arquivos do KDE) indexava $HOME inteiro com extracao de
  # conteudo: 1,78 milhao de arquivos, 5,5 GiB de indice e 1,1 GB de RAM
  # resident, o maior consumidor de memoria da sessao.
  #
  # As chaves abaixo seguem o schema real do Baloo 6 (baloosettings.kcfg):
  # "exclude folders" e "exclude filters" (com espaco). Escrever
  # "excludeFolders"/"excludeFilters" nao tem efeito nenhum — o baloo ignorava
  # e continuava indexando node_modules, target/ e .venv dos projetos.
  #
  # Resultado com esta config: indice de 5,5 GiB -> 96 MiB, RAM do indexador
  # de 1,1 GB -> 156 MB, e a busca do Plasma continua funcionando.
  xdg.configFile."baloofilerc" = {
    text = ''
      [General]
      dbVersion=2
      folders[$e]=$HOME/,$HOME/GoogleDrive/
      exclude folders[$e]=$HOME/Games/,$HOME/Videos/,$HOME/Vídeos/,$HOME/DaVinci Resolve Media/,$HOME/Restauracao/,$HOME/Downloads/
      exclude filters[$e]=*/node_modules/*,*/.pnpm-store/*,*/target/*,*/.venv/*,*/venv/*,*/dist/*,*/.git/*,*/.next/*,*/__pycache__/*
      only basic indexing=true
      index hidden folders=false
    '';
  };
}
