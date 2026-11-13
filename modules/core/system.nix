{ config, pkgs, lib, ... }:

{
  # Systemd Tweaks
  systemd = {
    enableEmergencyMode = false;
    settings.Manager = {
      RuntimeWatchdogSec = lib.mkDefault "15s";
      RebootWatchdogSec = lib.mkDefault "30s";
      KExecWatchdogSec = lib.mkDefault "1m";
    };
    sleep.settings.Sleep = {
      AllowSuspend = false;
      AllowHibernation = false;
    };
  };
  
  boot.initrd.systemd.suppressedUnits = lib.mkIf config.systemd.enableEmergencyMode [
    "emergency.service"
    "emergency.target"
  ];

  # Existing hosts retain 24.11; new hosts must preserve their installation value.
  system.stateVersion = lib.mkDefault "24.11";

  services.smartd = {
    enable = true;
    autodetect = true;
    notifications.mail.enable = false; # Set to true if you configure mail
  };
}
