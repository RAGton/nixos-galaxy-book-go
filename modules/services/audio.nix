{ ... }:

{
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;

    # Evita colisão de perfis (a2dp-source/a2dp-sink e hfp_hf) com dispositivos
    # dual-role como Amazon Echo no BlueZ 5.87: o PC atua apenas como fonte de
    # áudio (A2DP Source) e gateway para headsets (HFP AG).
    wireplumber.extraConfig."51-bluez-roles" = {
      "monitor.bluez.properties" = {
        "bluez5.roles" = [ "a2dp_source" "hfp_ag" ];
      };
    };
  };

  security.rtkit.enable = true;
  hardware.bluetooth.enable = true;
}
