# Homelab Documentation

This document provides a detailed overview of the server configuration, modules, and maintenance procedures.

## 📚 Table of Contents

1. [Hosts](#hosts)
2. [Core Modules](#core-modules)
3. [Security](#security)
4. [Storage](#storage)
5. [Secrets Management](#secrets-management)
6. [Maintenance](#maintenance)

---

## 🖥️ Hosts

### 1. Erotips

* **Role**: Legacy media server & Docker host; replaced by maxo
* **IP Address**: `192.168.1.44`
* **Interface**: `enp6s0`
* **Storage**: LVM `media-vol/media-lv` mounted at
  `/home/dvb/docker/volumes/media-stack_torrent-downloads/_data`.
  The configured GRUB disk and historical disk inventory conflict; see the
  [host inventory](hosts/erotips/README.md) before reusing or reinstalling it.
* **Services**:
  * Docker (with auto-prune)
  * Newt/Pangolin Tunnel
  * Media Stack (Ports: 5055, 8096, 7878, 8989, 5080, 9696)

### 2. Creamychocolat

* **Role**: General Purpose Server / VM
* **IP Address**: `192.168.1.35`
* **Interface**: `enp0s3`
* **Boot**: GRUB in UEFI mode, with root and EFI partitions identified by UUID.

### 3. Maxo

* **Role**: Docker, Newt/Pangolin tunnel, ZFS NAS (Samba and NFS)
* **IP Address**: `192.168.1.3/24`, interface `eno2`
* **Boot**: UEFI systemd-boot
* **Storage**: `tank` mirror and single-disk `data` pool; see
  [provisioning notes](hosts/maxo/storage.md).

### 4. Challenger

* **Role**: Headless AI and Blender compute; future 10 Gb/s storage server
* **Hardware**: ThinkStation P330, i7-8700, approximately 32 GB DDR4,
  RTX 4070 SUPER, SanDisk 512 GB SATA SSD
* **IP Address**: `192.168.1.10/24`, interface `eno1`
* **Boot**: UEFI systemd-boot; existing state version `25.11`
* **GPU**: NVIDIA open kernel modules, stable user-space driver, Docker CDI,
  native CUDA/OptiX-enabled Blender
* **Maintenance**: Upgrades staged for next manual reboot, without service
  activation during long jobs
* **Migration**: Reuse NixOS and remove old k3s/container data after first boot.
  Follow the [host documentation](hosts/challenger/README.md) before deployment.

---

## 🧩 Core Modules

The configuration is split into modular files located in `modules/core/`:

| Module | Description |
| :--- | :--- |
| `default.nix` | Entry point importing all other modules. |
| `nix.nix` | Nix settings, experimental features, and garbage collection. |
| `locale.nix` | Timezone (`Europe/Paris`), Locale (`fr_FR`), and Keymap (`azerty`). |
| `networking.nix` | NetworkManager and Firewall configuration. |
| `security.nix` | Hardening, Fail2Ban, Sops, and SSH settings. |
| `users.nix` | User definitions (`urbai`) and SSH keys. |
| `packages.nix` | Common system packages (git, vim, htop, etc.). |
| `system.nix` | Systemd tweaks, watchdog, and default state version for existing hosts. |
| `shell.nix` | Zsh and Starship configuration. |

---

## 🛡️ Security

The system is hardened with the following features:

* **Kernel Hardening**: Sysctl tweaks to prevent IP spoofing, redirect attacks, and disable Magic SysRq.
* **AppArmor**: Enabled for mandatory access control.
* **Auditd**: System audit daemon enabled.
* **SSH**:
  * Password authentication DISABLED.
  * Root login DISABLED.
  * Public Key authentication ONLY.
  * Forwarding (TCP, X11, Agent) DISABLED.
* **Fail2Ban**: Bans IPs for 1 hour after 5 failed SSH attempts.
* **Sudo**: Restricted to `wheel` group.

The tunnel module runs Newt (Pangolin). See the
[configuration review](docs/configuration-review.md) for its lifecycle issues.

---

## 💾 Storage (Erotips)

The `erotips` host uses LVM to combine two disks into a single logical volume for media storage.

* **Physical Volumes**: Historical references disagree; verify with `pvs`,
  `lsblk`, and disk serials before any changes.
* **Volume Group**: `media-vol`
* **Logical Volume**: `media-lv`
* **Mount Point**: `/home/dvb/docker/volumes/media-stack_torrent-downloads/_data`

**Legacy Setup Script**: `setup-lvm.sh` is destructive and uses unverified
`/dev/sdX` names. Do not run it against the current disk layout.

---

## 🔑 Secrets Management

Secrets are managed using **Sops** and **Age**.

* **File**: `secrets/secrets.yaml`
* **Config**: `.sops.yaml`
* **Key Location**: `/var/lib/sops-nix/key.txt` on the host.

### Adding/Editing Secrets

To edit secrets, run:

```bash
sops secrets/secrets.yaml
```

### Key Rotation

If you need to rotate keys or add a new host:

1. Add the new host's Age public key to `.sops.yaml`.
2. Run `sops updatekeys secrets/secrets.yaml`.

---

## 🛠️ Maintenance

### Updating the System

To update the flake inputs (nixpkgs, etc.) and rebuild:

```bash
nix flake update
sudo nixos-rebuild switch --flake .#<hostname>
```

All hosts run a daily automatic upgrade from
`github:UrbsKali/homelab-nix-config#<hostname>` at `04:15`, with up to `45min`
of randomized delay. Existing hosts allow required reboots between `04:00`
and `06:00`. Challenger uses `nixos-rebuild boot` and never reboots
automatically; schedule a manual reboot after its jobs finish. Commit and
publish `flake.lock` and host changes so remote upgrades use reviewed inputs.

`system.stateVersion` records installation compatibility defaults; do not
increase it merely when updating Nixpkgs or the kernel.

### Garbage Collection

Garbage collection is automated to run weekly, deleting generations older than 30 days. To run manually:

```bash
nix-collect-garbage -d
```
