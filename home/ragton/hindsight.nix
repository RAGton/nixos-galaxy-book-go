{ inputs, pkgs, ... }:

let
  forkSource = inputs.hindsight-auradesk;
  serviceVenv = "/home/ragton/.local/share/hindsight-auradesk/service-venv";

  serviceStart = pkgs.writeShellApplication {
    name = "hindsight-service-start";
    runtimeInputs = [ pkgs.bash pkgs.coreutils pkgs.git pkgs.gnugrep ];
    text = ''
      export FORK_ROOT="${forkSource}"
      export HINDSIGHT_FORK_REVISION="${inputs.hindsight-auradesk.rev}"
      export SERVICE_VENV="${serviceVenv}"
      exec ${forkSource}/scripts/service/hindsight-start-fork local
    '';
  };

  serviceStop = pkgs.writeShellApplication {
    name = "hindsight-service-stop";
    runtimeInputs = [ pkgs.bash pkgs.coreutils pkgs.git pkgs.gnugrep ];
    text = ''
      export FORK_ROOT="${forkSource}"
      export HINDSIGHT_FORK_REVISION="${inputs.hindsight-auradesk.rev}"
      export SERVICE_VENV="${serviceVenv}"
      exec ${forkSource}/scripts/service/hindsight-stop-fork local
    '';
  };
in

{
  # Sobe automaticamente o daemon local do Hindsight (:8919) ao fazer login.
  systemd.user.services.hindsight = {
    Unit = {
      Description = "Hindsight Local Memory Daemon (profile: local @ :8919)";
      After = [ "network-online.target" ];
      Wants = [ "network-online.target" ];
      ConditionPathExists = "%h/.hindsight/profiles/local.env";
    };

    Service = {
      Type = "oneshot";
      RemainAfterExit = true;
      TimeoutStartSec = "180s";
      ExecStart = "${serviceStart}/bin/hindsight-service-start";
      ExecStop = "${serviceStop}/bin/hindsight-service-stop";
    };

    Install = {
      WantedBy = [ "default.target" ];
    };
  };
}
