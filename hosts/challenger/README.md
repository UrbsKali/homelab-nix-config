# Challenger

Challenger is a Lenovo ThinkStation P330 (`30C5S0JE00`) intended for AI workloads,
Blender rendering, and future 10 Gb/s network storage.

## Deployment status

The host is configured for headless GPU-enabled Docker, native Blender CLI,
and a future role serving storage. Its existing disk UUIDs, UEFI systemd-boot
setup, and installation state version `25.11` are preserved. It has been
evaluated locally, but has not been deployed or tested on the physical machine.

The previous hostname was `flo`, running k3s with local PVC data. The selected
migration keeps NixOS and deletes old k3s/container data after rebooting into the
new generation. This avoids installation media or physical intervention. It
does not erase the OS, home directories, or every file on the SSD.

## Inventory

| Component | Reported specification |
| --- | --- |
| CPU | Intel Core i7-8700, 6 cores / 12 threads, up to 4.60 GHz |
| Memory | 31.18 GiB usable DDR4 (approximately 32 GB installed) |
| Compute GPU | NVIDIA GeForce RTX 4070 SUPER |
| Integrated GPU | Intel UHD Graphics 630 |
| System disk | SanDisk SD9TB8W512G1001, serial `1838CD802534`, 476.9 GiB |
| Disk layout | `/dev/sda1`: 1 GiB EFI; `/dev/sda2`: 467.1 GiB ext4; `/dev/sda3`: 8.8 GiB swap |
| Management NIC | `eno1`, current address `192.168.1.10/24` |
| Locale | `fr_FR.UTF-8`, timezone `Europe/Paris` |
| Observed kernel | `6.12.93`, before applying this flake |
| Firmware | UEFI x64; systemd-boot; Secure Boot disabled |

The PSU, GPU VRAM, and future 10 Gb NIC still need inventory. The supplied
root/EFI/swap UUIDs are recorded in `hardware-configuration.nix`. Runtime pod
tmpfs mounts and PVC bind mounts from `nixos-generate-config` were excluded.
Its `not a btrfs filesystem` probe errors refer to existing runtime mounts;
the root filesystem is ext4, so no Btrfs configuration is added.

The current lock evaluates to kernel `6.18.52`, NVIDIA `595.71.05`, Docker
`29.8.0`, and Blender `5.1.1`. Update the lock deliberately after validation;
the NVIDIA package comes from the selected kernel's package set.

## Configuration

- Shared core: SSH keys, SOPS user password, firewall, locale, SMART monitoring.
- NVIDIA stable driver branch with open kernel modules and persistence daemon.
- Native CDI GPU access in Docker, without the deprecated `enableNvidia` option.
- Blender built with CUDA and OptiX; no desktop or display manager enabled.
- Docker data under `/var/lib/docker`, bounded logs, automatic pruning disabled.
- Weekly SSD TRIM. Only SSH is opened in the host firewall.
- Automatic upgrades use `boot`, with automatic reboots disabled. The running
  system stays unchanged until a manual reboot after jobs have finished.
- No storage sharing, mounts, jumbo frames, or speculative NIC drivers yet.

Docker group membership grants root-equivalent control. Use trusted workloads.
The GPU is shared by all jobs: coordinate AI and render jobs to avoid VRAM
exhaustion. Global `cudaSupport` is intentionally avoided: it would rebuild many
unrelated packages. The CUDA-enabled Blender override can itself require a large
local build if no matching substitute is available.

## Complete onboarding

1. Verify `eno1` and gateway `192.168.1.1` with `ip -br address` and `ip route`.
   The confirmed management address is `192.168.1.10/24`. Do not format or
   repartition the SSD. Keep the existing boot generation for recovery.

2. Provision a dedicated Age identity at `/var/lib/sops-nix/key.txt`, mode `0600`
   in a root-owned directory mode `0700`. On a trusted administration machine,
   add **only its public recipient** to `.sops.yaml` and run:

   ```bash
   sops updatekeys secrets/secrets.yaml
   ```

   The shared core needs to decrypt `user_passwords/urbai` before creating the
   immutable user account. Confirm you possess the enrolled SSH private key and
   know the SOPS-managed password for sudo before rebooting. Root SSH is disabled
   by the new generation; access will be through `urbai`. If a remote console is
   available, keep it ready for the first boot.
   Never commit, paste, or embed an Age private key in an installer.

3. Ensure the new files and `flake.lock` are tracked by Git; local Git flakes
   omit untracked files. Review and commit them before remote builds or upgrades.
   First build locally, without activation:

   ```bash
   nix flake check --no-build
   nix build .#nixosConfigurations.challenger.config.system.build.toplevel
   ```

   Then, **on challenger**, stage the generation and reboot when idle:

   ```bash
   sudo nixos-rebuild boot --flake .#challenger
   sudo reboot
   ```

   The old k3s services continue running until reboot; the new generation does
   not enable them. After reboot, test a **new** SSH session as `urbai` and run
   `sudo -v` before proceeding. Keep an older boot generation until GPU, SSH,
   and disk checks pass. Automatic upgrades fetch the GitHub flake, so publish
   the reviewed configuration before
   expecting the timer to find this host.

## Remove the old workload data

After successfully booting as `challenger`, before starting any new workload:

```bash
sudo bash hosts/challenger/cleanup-k3s.sh --dry-run
sudo bash hosts/challenger/cleanup-k3s.sh --purge
sudo systemctl start docker.socket docker.service
```

The purge permanently deletes:

- `/var/lib/rancher/k3s`, including the former Matrix/Tuwunel local PVC;
- `/var/lib/kubelet`, `/var/lib/cni`, `/etc/rancher/k3s`, `/etc/cni/net.d`;
- old pod/container logs in `/var/log/pods` and `/var/log/containers`, and
  root's Kubernetes client state in `/root/.kube`;
- `/var/lib/docker` and `/var/lib/containerd`, including images and named volumes.

The helper checks hostname, the supplied root UUID, and the physical SSD serial.
It rejects active k3s/kubelet services, unexpected symlinks, and mounts inside
deletion targets. Purge stops Docker/containerd first and leaves them stopped.
If it refuses a remaining mount, inspect it and the process holding it before
retrying; do not bypass the check. Custom storage paths outside this list need
separate inventory. User home directories, the Nix store, and system journal
remain intact; only root's `.kube` directory is included in the purge.

This is logical data deletion, not a secure SSD erase. After purging PVCs,
booting the old generation will not restore the old applications' data. Do not
remove the previous boot generation until migration verification is complete.

## Verify GPU and rendering

After booting the new generation:

```bash
nvidia-smi
nvidia-ctk cdi list
systemctl status nvidia-persistenced nvidia-container-toolkit-cdi-generator docker
journalctl -b -u nvidia-container-toolkit-cdi-generator
docker run --rm --device=nvidia.com/gpu=all ubuntu:24.04 nvidia-smi -L
blender --background --factory-startup --engine CYCLES --render-frame 1 -- --cycles-device OPTIX
systemctl list-timers nixos-upgrade.timer fstrim.timer
```

The Docker test checks driver/device injection; test the actual CUDA application
image separately. Pin workload images by digest for reproducible deployments.
Select an image whose CUDA requirement is supported by the installed driver;
the CUDA version printed by `nvidia-smi` describes driver capability, not an
installed development toolkit.

For a project render, place Blender arguments before `--` and Cycles arguments
after it:

```bash
blender --background scene.blend --engine CYCLES --render-output /path/to/output/frame_ --render-frame 1 -- --cycles-device OPTIX
```

Check logs for an OptiX device and successful rendering. A successful CPU render
alone does not validate GPU support. For AI applications, bind web endpoints to
loopback or an explicitly chosen trusted address. Published Docker ports need
their own exposure review; do not assume NixOS firewall ports constrain them.
No AI server or public API is started by this configuration.

## Future 10 Gb/s storage

Challenger will export its own storage. Record NIC model, PCIe slot, interface
name, client IPs, protocol, capacity, redundancy, and backup target before adding
mounts or exports.

- Keep `eno1` for management initially; put storage on a dedicated interface and
  subnet without a second default gateway. Check motherboard slot wiring and
  available lanes before selecting a NIC alongside the GPU.
- Start with MTU 1500. Use jumbo frames only after verifying the complete path.
- Measure the network independently with `iperf3`, then measure storage. Run the
  temporary iperf server only on the chosen address and allow TCP 5201 only from
  its test peer while testing. Inspect link negotiation with `ethtool`.
- 10 Gb/s is 1.25 GB/s before protocol overhead. A single SATA SSD can bottleneck
  sustained transfers; benchmark before investing in disks or tuning sysctls.
- Keep render scratch and model caches local where practical. Separate datasets
  and backups from disposable caches. Redundancy and snapshots do not replace
  independent backups.
- For NFS/SMB exports, coordinate user IDs and restrict access to intended clients.
  Add explicit mount dependencies so services cannot write to the system SSD
  when their data filesystem is unavailable.

## References

- [Pinned NixOS NVIDIA module](https://github.com/NixOS/nixpkgs/blob/6d663c0533ff269008fb84e45930151e37c99db9/nixos/modules/hardware/video/nvidia.nix)
- [Pinned NixOS CDI module](https://github.com/NixOS/nixpkgs/blob/6d663c0533ff269008fb84e45930151e37c99db9/nixos/modules/services/hardware/nvidia-container-toolkit/default.nix)
- [Pinned Blender package and CUDA flags](https://github.com/NixOS/nixpkgs/blob/6d663c0533ff269008fb84e45930151e37c99db9/pkgs/by-name/bl/blender/package.nix)
- [NVIDIA CDI documentation](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/cdi-support.html)
- [Blender command-line rendering](https://docs.blender.org/manual/en/latest/advanced/command_line/render.html)
- [Docker firewall behavior](https://docs.docker.com/engine/network/packet-filtering-firewalls/)
