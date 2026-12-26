{ ... }:

{
  zramSwap = {
    enable = true;
    memoryPercent = 50;
  };

  # Reduz travamentos sob pressão de memória em 16 GB RAM + zram.
  boot.kernel.sysctl = {
    "vm.page-cluster" = 0;
    "vm.watermark_boost_factor" = 0;
    "vm.watermark_scale_factor" = 125;
  };

  # Encerra processos que estouram a memória antes de congelar o desktop.
  # Os limiares acima do padrao (10%/10%) fazem o earlyoom agir antes do
  # OOM killer global do kernel: o OOM global abria o Chrome e o Bitwarden
  # (electron) com SIGKILL, encerrando o trabalho em andamento.
  services.earlyoom = {
    enable = true;
    freeMemThreshold = 12;
    freeSwapThreshold = 25;
    freeMemKillThreshold = 6;
    freeSwapKillThreshold = 10;
    # Mostra quem foi morto em vez de sumir com o app sem aviso.
    enableNotifications = true;
  };
}
