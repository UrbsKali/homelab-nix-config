# Homelab NixOS Configuration

This repository contains the NixOS Flake configuration for my homelab infrastructure. It is designed to be modular, secure, and reproducible.

## 🏗️ Architecture

The configuration is built using **Nix Flakes** and structured into reusable modules.

* **Hosts**:
  * `erotips` (192.168.1.44): Media server & Docker host with LVM storage.
  * `creamychocolat` (192.168.1.35): General purpose server.
  * `maxo` (192.168.1.3): Docker, Newt tunnel, and ZFS NAS.
  * [`challenger`](hosts/challenger/README.md) (192.168.1.10): Headless NVIDIA AI and Blender node; future 10 Gb/s storage server.
* **Core Modules**: Common configuration applied to all hosts (Security, Networking, Users, Shell).
* **Services**: Specific service definitions (Docker, Tunnels).

## 🚀 Quick Start

### Prerequisites

* NixOS installed on the target machine.
* `git` and `sops` installed.
* SSH access to the machine.

### Installation

1. **Clone the repository:**

    ```bash
    git clone https://github.com/UrbsKali/homelab-nix-config.git /etc/nixos
    cd /etc/nixos
    ```

2. **Setup Secrets:**
    Ensure your Age private key is present at `/var/lib/sops-nix/key.txt`.

3. **Apply Configuration:**

    ```bash
    # For erotips
    sudo nixos-rebuild switch --flake .#erotips

    # For creamychocolat
    sudo nixos-rebuild switch --flake .#creamychocolat

    # For maxo
    sudo nixos-rebuild switch --flake .#maxo

    # For challenger, stage the GPU/kernel change and reboot when idle.
    # Complete SOPS enrollment and the migration checklist in its host README first.
    sudo nixos-rebuild boot --flake .#challenger
    ```

## Updating the Pangolin tunnel

From this repository, run:

```bash
nix flake update nixpkgs-unstable
nix run .#update-pangolin
```

The updater checks GitHub for the latest stable Pangolin CLI release, updates
the pinned version and source/dependency hashes in `pkgs/pangolin-cli.nix`, and
builds it. Embedded Newt and Olm versions come from that release's `go.mod`.
The tunnel uses unstable's package whenever its version is equal to or newer
than the upstream pin; otherwise it builds the pinned upstream release using
unstable's tools. This also applies to future releases such as `0.22.0`.

Review and commit the updated package and `flake.lock`, then rebuild your hosts
as usual. A rebuild alone uses the recorded pins; run the updater to discover
new releases without waiting for Nixpkgs.

## 🔐 Key Features

* **Security Hardened**: Kernel hardening, AppArmor, Auditd, Fail2Ban, and restricted SSH.
* **Secret Management**: All secrets are encrypted using **Sops** with **Age**.
* **Automatic Updates & Reboots**: Existing hosts may reboot in their maintenance window. Challenger stages upgrades for its next manual reboot to protect long GPU jobs.
* **Modular Design**: Configuration is split into logical components (Networking, Security, System, etc.).
* **Zsh & Starship**: Pre-configured shell environment.

For detailed documentation, please refer to [doc.md](./doc.md).
See the [configuration review](docs/configuration-review.md) for prioritized maintenance and security findings.
