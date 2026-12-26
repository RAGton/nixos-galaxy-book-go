{ pkgs, ... }:

let
  # Assistente rápido para conectar a conta Google e ativar a montagem em ~/GoogleDrive.
  gdriveSetup = pkgs.writeShellApplication {
    name = "gdrive-setup";
    runtimeInputs = [ pkgs.rclone pkgs.systemd ];
    text = ''
      echo "=== Configuração do Google Drive (rclone) ==="
      echo "1) Escolha 'n' (New remote)"
      echo "2) Nome do remote: gdrive"
      echo "3) Storage: drive (Google Drive)"
      echo "4) Deixe client_id, client_secret e root_folder_id em branco (Enter) e faça login no navegador."
      echo ""
      rclone config
      echo ""
      echo "Ativando serviço rclone-gdrive em ~/GoogleDrive..."
      systemctl --user daemon-reload
      systemctl --user enable --now rclone-gdrive.service
      systemctl --user status rclone-gdrive.service --no-pager
    '';
  };
in
{
  programs.fuse.userAllowOther = true;

  environment.systemPackages = [
    pkgs.rclone
    gdriveSetup
  ];
}
