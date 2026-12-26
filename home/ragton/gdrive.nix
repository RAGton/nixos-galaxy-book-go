{ pkgs, ... }:

{
  # Monta o Google Drive como pasta real em ~/GoogleDrive (igual ao Google Drive for Desktop no Windows),
  # com cache VFS completo para abrir/editar arquivos no Dolphin, VS Code, terminal e qualquer app.
  systemd.user.services.rclone-gdrive = {
    Unit = {
      Description = "Google Drive Mount (rclone FUSE)";
      After = [ "network-online.target" ];
      Wants = [ "network-online.target" ];
      # Só inicia depois que o usuário autenticar o remote via `gdrive-setup` (ou `rclone config`).
      ConditionPathExists = "%h/.config/rclone/rclone.conf";
    };

    Service = {
      Type = "notify";
      Environment = [
        "PATH=/run/wrappers/bin:${pkgs.rclone}/bin:${pkgs.coreutils}/bin"
      ];
      ExecStartPre = "${pkgs.coreutils}/bin/mkdir -p %h/GoogleDrive";
      ExecStart = builtins.concatStringsSep " " [
        "${pkgs.rclone}/bin/rclone mount drive: %h/GoogleDrive"
        "--vfs-cache-mode full"
        "--vfs-cache-max-age 24h"
        "--vfs-cache-max-size 10G"
        "--dir-cache-time 72h"
        "--poll-interval 15s"
        "--buffer-size 32M"
        "--vfs-read-ahead 128M"
        "--umask 022"
      ];
      ExecStop = "/run/wrappers/bin/fusermount -uz %h/GoogleDrive";
      Restart = "on-failure";
      RestartSec = "10s";
    };

    Install = {
      WantedBy = [ "default.target" ];
    };
  };
}
