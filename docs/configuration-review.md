# Configuration review — 2026-11-13

Scope: all tracked Nix modules, host definitions, installer/storage scripts,
repository documentation, and the existing local flake lock. This is a static
review plus Nix evaluation; no remote machine was accessed or modified.

## Addressed in this change

- Added challenger with its supplied disk UUIDs, UEFI bootloader, state version
  `25.11`, and confirmed management address. Excluded transient k3s pod mounts.
- Added a headless NVIDIA compute module with native Docker CDI and explicit
  CUDA/OptiX Blender support. No AI services or storage exports are exposed yet.
- Protected challenger jobs with `autoUpgrade.operation = "boot"` and no
  automatic reboot; disabled image/container pruning on this host.
- Enabled SSD TRIM and added GPU/network inspection tools to challenger.
- Made shared reboot policy, installation state version, Docker data root, and
  prune policy overridable defaults. Existing hosts retain their values.
- Removed `flake.lock` from `.gitignore`. It was present locally but untracked,
  so Git flake consumers did not use it. Include it in the next commit; keeping
  its existing pins avoids an unreviewed fleet-wide package upgrade.
- Corrected maxo's documented IP, missing host entries, the media mount path,
  and the tunnel product name.
- Added an explicit, machine-checked cleanup helper for challenger's old k3s
  and container data; it defaults to a dry run and is never run on activation.

## Highest priority before reuse or deployment

| Finding | Evidence and action |
| --- | --- |
| Installer embeds the shared Age private key | `hosts/creamychocolat/iso.nix` copies `/var/lib/sops-nix/key.txt` into a derivation and ISO. Anyone with that artifact or relevant store access could read it. Stop using this installer, provision a per-host identity out of band, and assess whether an exposed key and affected application credentials need rotation. Do not place private keys in Nix paths. |
| Installer wipes a hard-coded disk and cannot reproduce its target layout | The same ISO repartitions `/dev/sda` as MBR with one ext4 partition, while creamychocolat expects UUID-based root, EFI, and swap plus a UEFI GRUB loader. Replace it with an explicitly targeted install plan before use. |
| Legacy LVM script disagrees with disk inventories | `setup-lvm.sh` initializes `/dev/sda` and `/dev/sdb`; erotips' default module says its boot disk is `/dev/sda`, while its README says the system disk was `/dev/sdc`. Verify live serials and `pvs`; use `/dev/disk/by-id` before rewriting any provisioning script or bootloader target. |
| Challenger requires SOPS enrollment before activation | The immutable `urbai` user needs `user_passwords/urbai`, and root SSH is disabled. Enroll the new public Age recipient, re-encrypt secrets, provision its private identity securely, and verify the SSH key and sudo password before rebooting. Maxo also has no named recipient in `.sops.yaml`; check whether it is using a shared identity. |

These legacy installer/scripts are not imported by challenger's host module.
Their destructive behavior was left unchanged to avoid silently altering
unrelated provisioning procedures.

## Service reliability and storage

| Priority | Finding | Suggested follow-up |
| --- | --- | --- |
| High | Tunnel uses `/root/newt` with `Type=oneshot`, `RemainAfterExit`, and no restart policy. A long-running client can hit startup timeout, and runtime failure is not supervised. Credentials are passed on the command line. | Migrate to the pinned NixOS `services.newt` module, with a SOPS-rendered runtime environment file and a packaged client. Validate Pangolin compatibility and reachability before replacing the existing remote access path. |
| High | `hosts/maxo/storage.md` creates `tank/ente`, but the host and Docker dependency require `tank/s3`. | Check live `zfs list`. Correct provisioning documentation or deliberately migrate the dataset; do not blindly create or rename a live dataset. |
| High | Maxo explicitly requires Docker and S3 mounts, but not every data path used by containers, such as `/data/media`. | Inventory Compose bind mounts and use `RequiresMountsFor` on all required persistent paths to prevent writes into an unmounted directory on the root SSD. |
| High | `data` is a single-disk ZFS pool; there are scrubs but no declared snapshot/replication or application backup jobs. | Establish independent backups and restore tests. A mirror and snapshots do not protect against every loss scenario. Keep valuable datasets separate from disposable data. |
| Medium | SMART monitoring has mail notifications disabled and no other alert destination is declared. | Add a known notification destination for disk and ZFS failures; verify delivery. Avoid enabling an unconfigured mailer. |
| Medium | Creamychocolat combines NetworkManager, a static interface address, and generated DHCP defaults. | Inspect its active NetworkManager profiles before choosing one network manager and making the interface static-only, as maxo and erotips already do. |
| Medium | Maxo exports NFS to the entire `192.168.1.0/24`; Samba opens its firewall globally. | Define intended clients/interfaces, explicitly choose NFS versions and identity mapping, and scope firewall access accordingly. LAN access alone is not strong authentication. |
| Medium | ZFS is configured to import pools, but pool creation and dataset state are outside the flake. | Record actual pool topology, disk serials, mountpoints, recovery/import steps, and backup locations. Review SMR suitability for the listed disks using exact manufacturer model data before changing storage hardware. |

## Security, maintenance, and reproducibility

- Docker group members have root-equivalent control. Rootless execution may
  suit some workloads, but requires GPU, networking, and storage validation.
- Docker manages forwarding/NAT rules for published ports. Review Compose port
  bindings and container firewall paths separately from host input ports;
  [Docker's firewall documentation](https://docs.docker.com/engine/network/packet-filtering-firewalls/)
  explains the relevant traffic flow. Binding management APIs to loopback is
  preferable unless clients require direct access.
- The shared `system.autoUpgrade` switches existing hosts live and permits
  reboot. Decide whether storage nodes should stage changes like challenger,
  and ensure backups are complete before planned activation. The persistent
  timer can catch up after downtime.
- The download buffer is configured to 2 GiB on every host. Measure whether it
  helps; consider the Nix default on memory-constrained systems. Do not enable
  global CUDA support just to accelerate one application.
- `nixpkgs-unstable` is declared but unused by the current modules. Remove it
  if no planned use needs it, reducing lock maintenance.
- Existing hosts use state version `24.11`. Preserve it unless an intentional
  migration requires otherwise. Challenger retains `25.11`; this is independent
  of the evaluated NixOS package release.
- AppArmor and auditd are enabled, but that alone does not establish coverage
  for every workload. Inspect loaded profiles and useful audit rules before
  treating the whole fleet as comprehensively hardened.
- Emergency mode is disabled globally, Magic SysRq is disabled, and short
  watchdog timeouts are configured. Review recovery access and watchdog behavior
  on real hardware before tightening these policies further.
- Add CI that evaluates every host with the committed lock. A successful Nix
  evaluation catches option and assertion errors, but does not validate live
  storage, secret decryption, networking, NVIDIA execution, or backups.

## Challenger capacity and future upgrades

Keep the current stable driver/kernel pairing until a real CUDA container and
an OptiX render pass. The configured Blender package explicitly enables both
backends; the default package does not. CUDA-enabled builds may be expensive
without a binary substitute. Driver and toolkit versions must be compatible
with the selected AI application images.

Before purchasing a 10 Gb NIC, inventory available PCIe lanes/slots, GPU
clearance, PSU capacity, thermals, cabling, and switch ports. The reported SATA
SSD can limit storage throughput well below a 10 Gb/s link's theoretical
1.25 GB/s. Measure network and disk performance independently, start at MTU
1500, and add storage redundancy and backup capacity based on actual data needs.
The roughly 32 GB RAM and GPU memory will also constrain model size and render
scenes; inventory VRAM with `nvidia-smi` before selecting workloads.

Hardware choices, storage protocol, access policy, and alert destination remain
open decisions. No speculative tuning, storage formatting, secret rotation,
or unrelated service migration is performed by this change.

## Validation performed

- `nix flake check path:. --offline --no-build --no-write-lock-file` passed for
  all four NixOS configurations; no evaluation warnings were reported.
- Evaluated challenger's full system derivation and recorded package versions.
  Packages were not built and GPU behavior was not tested on the machine.
- Compared the affected default settings with the original commit: existing
  hosts retain their state versions, upgrade/reboot policy, Docker data root,
  and prune behavior.
- `bash -n` passed for the cleanup helper. Non-destructive fixture checks
  accepted an ordinary directory and rejected target/child mounts and symlinks;
  a sibling mount did not trigger a false positive. Invalid arguments and an
  unprivileged purge were also rejected. No actual purge was executed.
- `git diff --check` passed. New files, including the previously ignored lock,
  still need inclusion in the user's next commit.
