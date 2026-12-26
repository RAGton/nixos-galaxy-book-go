{ ... }:

{
  # Sobe o servidor do RustDesk na sessão gráfica Wayland do usuário.
  systemd.user.services.rustdesk-server = {
    Unit = {
      Description = "RustDesk Server (User Wayland Session)";
      After = [
        "graphical-session.target"
        "network-online.target"
      ];
      Wants = [ "network-online.target" ];
      PartOf = [ "graphical-session.target" ];
    };

    Service = {
      Type = "simple";
      ExecStart = "/run/current-system/sw/bin/rustdesk --server";
      Restart = "on-failure";
      RestartSec = "5s";
    };

    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };
}
