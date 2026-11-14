{ lib, pkgs, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ../../modules/core
    ../../modules/services/docker.nix
    ../../modules/services/nvidia-compute.nix
    ../../modules/services/tunnel.nix
  ];

  networking.hostName = "challenger";

  # Fixed management address; keep future storage traffic on its own interface.
  networking.networkmanager.enable = lib.mkForce false;
  networking.useDHCP = lib.mkForce false;
  networking.interfaces.eno1.ipv4.addresses = [{
    address = "192.168.1.4";
    prefixLength = 24;
  }];
  networking.defaultGateway = "192.168.1.1";
  networking.nameservers = [ "1.1.1.1" "8.8.8.8" ];

  # This is a new data directory, not the legacy media host's Docker tree.
  virtualisation.docker.daemon.settings.data-root = "/var/lib/docker";
  # Keep stopped jobs and their images available until explicitly cleaned up.
  virtualisation.docker.autoPrune.enable = false;

  # Stage upgrades without restarting services or interrupting GPU jobs.
  system.autoUpgrade.operation = "boot";
  system.autoUpgrade.allowReboot = false;

  services.fstrim.enable = true;
  environment.systemPackages = with pkgs; [ ethtool iperf3 pciutils ];

  services.tunnel = {
    enable = true;
    secrets = {
      id = "tunnel-challenger/id";
      secret = "tunnel-challenger/secret";
      endpoint = "tunnel-challenger/endpoint";
    };
  };

  system.stateVersion = "25.11";

  # Preserve the existing UEFI systemd-boot installation.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  # Add storage exports after disks, protocol, and client access are specified.
}
