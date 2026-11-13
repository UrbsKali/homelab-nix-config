{ pkgs, ... }:

{
  # Selecting the driver also loads it on headless hosts; Xorg stays disabled.
  nixpkgs.config.allowUnfree = true;
  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.graphics.enable = true;
  hardware.nvidia = {
    # Ada (RTX 4070 SUPER) supports the open kernel modules. User-space CUDA
    # and OptiX libraries still come from NVIDIA's unfree driver package.
    open = true;
    branch = "stable";
    nvidiaSettings = false;
    nvidiaPersistenced = true;
    powerManagement.enable = false;
  };

  # Native CDI devices for Docker: --device=nvidia.com/gpu=all.
  hardware.nvidia-container-toolkit.enable = true;
  users.users.urbai.extraGroups = [ "video" "render" ];

  environment.systemPackages = with pkgs; [
    # The default Blender build does not enable CUDA/OptiX.
    (blender.override { cudaSupport = true; })
    nvtopPackages.nvidia
  ];
}
