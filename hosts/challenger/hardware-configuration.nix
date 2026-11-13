# Based on nixos-generate-config output supplied for challenger.
# Transient kubelet projected volumes and pod bind mounts are intentionally
# excluded: they belong to the retired k3s installation, not this host's disks.
# Regenerate after reformatting: a clean reinstall creates new filesystem UUIDs.
{ config, lib, modulesPath, ... }:

{
  imports = [ (modulesPath + "/installer/scan/not-detected.nix") ];

  boot.initrd.availableKernelModules = [ "xhci_pci" "ahci" "sd_mod" ];
  boot.kernelModules = [ "kvm-intel" ];

  fileSystems."/" = {
    device = "/dev/disk/by-uuid/021fa0d7-4b46-4326-ac1d-e1149e397ba6";
    fsType = "ext4";
  };
  fileSystems."/boot" = {
    device = "/dev/disk/by-uuid/7953-FB35";
    fsType = "vfat";
    options = [ "fmask=0077" "dmask=0077" ];
  };
  swapDevices = [
    { device = "/dev/disk/by-uuid/c9f30bc9-e505-4377-879a-e51ff9ec1633"; }
  ];

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.cpu.intel.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
}
