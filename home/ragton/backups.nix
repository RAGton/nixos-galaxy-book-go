{ pkgs, ... }:

let
  glacierBackup = pkgs.writeShellApplication {
    name = "glacier-backup";
    runtimeInputs = with pkgs; [
      coreutils
      gzip
      gnutar
      rclone
    ];
    text = ''
      set -euo pipefail

      STAMP="$(date +%F)"
      WORK="$(mktemp -d)"
      trap 'rm -rf "$WORK"' EXIT

      echo "[glacier-backup] Iniciando backup de $STAMP..."

      # 1. Dump do banco PostgreSQL embutido do Hindsight (se pg0 estiver ativo)
      PG_DUMP="$HOME/.pg0/installation/18.1.0/bin/pg_dump"
      if [ -x "$PG_DUMP" ]; then
        PGPASSWORD=hindsight LD_LIBRARY_PATH="$HOME/.pg0/installation/18.1.0/lib:''${NIX_LD_LIBRARY_PATH:-}" \
          "$PG_DUMP" -h 127.0.0.1 -p 5432 -U hindsight -d hindsight --clean --if-exists \
          | gzip -6 > "$WORK/hindsight-$STAMP.sql.gz"
        echo "[glacier-backup] Dump Hindsight gerado."
      else
        echo "[glacier-backup] Aviso: pg_dump do pg0 não encontrado, pulando dump SQL."
      fi

      # 2. Snapshot leve das configs críticas do Hermes e Hindsight
      TAR_ITEMS=()
      for p in \
        ".hermes/config.yaml" \
        ".hermes/SOUL.md" \
        ".hermes/memories" \
        ".hermes/hindsight/config.json" \
        ".hindsight/profiles"; do
        if [ -e "$HOME/$p" ]; then
          TAR_ITEMS+=("$p")
        fi
      done

      if [ "''${#TAR_ITEMS[@]}" -gt 0 ]; then
        tar -czf "$WORK/hermes-hindsight-configs-$STAMP.tar.gz" -C "$HOME" "''${TAR_ITEMS[@]}"
        echo "[glacier-backup] Snapshot de configs gerado."
      fi

      # 3. Envio para Google Drive (remote `drive:`)
      rclone copy "$WORK" "drive:Backups/glacier-auto/$STAMP" --transfers 2
      echo "[glacier-backup] Concluído em drive:Backups/glacier-auto/$STAMP"
    '';
  };
in
{
  home.packages = [ glacierBackup ];

  systemd.user.services.glacier-backup = {
    Unit = {
      Description = "Backup automático do Hindsight e configs Hermes para o Google Drive";
      After = [ "network-online.target" "hindsight.service" ];
      Wants = [ "network-online.target" ];
      ConditionPathExists = "%h/.config/rclone/rclone.conf";
    };

    Service = {
      Type = "oneshot";
      ExecStart = "${glacierBackup}/bin/glacier-backup";
    };
  };

  systemd.user.timers.glacier-backup = {
    Unit = {
      Description = "Agendamento diário do glacier-backup para o Google Drive";
    };

    Timer = {
      OnCalendar = "daily";
      Persistent = true;
      RandomizedDelaySec = "15m";
    };

    Install = {
      WantedBy = [ "timers.target" ];
    };
  };
}
