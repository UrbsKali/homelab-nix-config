{ config, lib, pkgs, inputs, ... }:

with lib;

let
  cfg = config.services.tunnel;
  pangolin = inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.pangolin-cli;
in
{
  options.services.tunnel = {
    enable = mkEnableOption "Tunnel Service";

    secrets = {
      id = mkOption {
        type = types.str;
        default = "tunnel/id";
        description = "Sops secret name for tunnel ID";
      };
      secret = mkOption {
        type = types.str;
        default = "tunnel/secret";
        description = "Sops secret name for tunnel secret";
      };
      endpoint = mkOption {
        type = types.str;
        default = "tunnel/endpoint";
        description = "Sops secret name for tunnel endpoint";
      };
    };
  };

  config = mkIf cfg.enable {
    sops.secrets.${cfg.secrets.id} = {};
    sops.secrets.${cfg.secrets.secret} = {};
    sops.secrets.${cfg.secrets.endpoint} = {};

    systemd.services.launch = {
      description = "Pangolin Site Tunnel";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      serviceConfig = {
        Type = "simple";
        Restart = "always";
        RestartSec = 5;
        ExecStart = "${pkgs.writeShellScript "launch-script" ''
          set -eu

          # Read secrets from sops files
          ID=$(cat ${config.sops.secrets.${cfg.secrets.id}.path})
          SECRET=$(cat ${config.sops.secrets.${cfg.secrets.secret}.path})
          ENDPOINT=$(cat ${config.sops.secrets.${cfg.secrets.endpoint}.path})

          exec ${lib.getExe pangolin} up site --id "$ID" --secret "$SECRET" --endpoint "$ENDPOINT"
        ''}";
      };
    };
  };
}
