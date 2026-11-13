#!/usr/bin/env bash
# Run ON challenger, after booting the new configuration and before new jobs.
# Deletes only the explicit directories below; no disk formatting or reboot.
set -euo pipefail

usage() {
  echo "Usage: sudo bash $0 [--dry-run|--purge]"
}

mode=${1:---dry-run}
if [[ $# -gt 1 || ( "$mode" != --dry-run && "$mode" != --purge ) ]]; then
  usage >&2
  exit 2
fi
if [[ $EUID -ne 0 ]]; then
  echo "Run as root on challenger." >&2
  exit 1
fi
if [[ $(hostname) != challenger ]]; then
  echo "Refusing: boot the challenger configuration first." >&2
  exit 1
fi

root_device=$(findmnt -nro SOURCE --target /)
root_uuid=$(blkid -s UUID -o value "$root_device")
if [[ "$root_uuid" != 021fa0d7-4b46-4326-ac1d-e1149e397ba6 ]]; then
  echo "Refusing: root filesystem does not match challenger's supplied UUID." >&2
  exit 1
fi
parent_disk=$(lsblk -nro PKNAME "$root_device")
disk_serial=$(lsblk -dnro SERIAL "/dev/$parent_disk")
disk_serial=${disk_serial//[[:space:]]/}
if [[ "$disk_serial" != 1838CD802534 ]]; then
  echo "Refusing: root disk does not match the supplied SanDisk serial." >&2
  exit 1
fi

# Refuse old services that could remount volumes or recreate data. Docker and
# containerd are handled below because the new profile enables Docker itself.
for unit in k3s.service k3s-agent.service kubelet.service; do
  if systemctl is-active --quiet "$unit"; then
    echo "Refusing: $unit is still active. Boot the new generation first." >&2
    exit 1
  fi
done

paths=(
  /var/lib/rancher/k3s
  /var/lib/kubelet
  /var/lib/cni
  /var/log/pods
  /var/log/containers
  /etc/rancher/k3s
  /etc/cni/net.d
  /root/.kube
  /var/lib/docker
  /var/lib/containerd
)

check_paths() {
  local path resolved target
  local mounts
  mounts=$(findmnt -rn -o TARGET)
  for path in "${paths[@]}"; do
    # Resolve parent symlinks too; never follow an unexpected alias elsewhere.
    resolved=$(realpath -m -- "$path")
    if [[ "$resolved" != "$path" || -L "$path" ]]; then
      echo "Refusing unexpected symlink: $path -> $resolved" >&2
      exit 1
    fi
    while IFS= read -r target; do
      if [[ "$target" == "$path" || "$target" == "$path/"* ]]; then
        echo "Refusing mounted path: $target (inside $path)." >&2
        exit 1
      fi
    done <<< "$mounts"
  done
}

echo "Target: challenger / SanDisk SD9TB8W512G1001 / serial 1838CD802534"
echo "Deletion scope (including all former local k3s PVCs and container images):"
printf '  %s\n' "${paths[@]}"

if [[ "$mode" == --dry-run ]]; then
  check_paths
  echo "Dry run only. --purge stops Docker/containerd and permanently deletes these paths."
  echo "If Docker has mounted paths here, stop it and repeat the dry run."
  exit 0
fi

# Prevent new containers while deleting their state. Units absent from this
# installation are skipped; genuine stop failures remain fatal.
for unit in docker.socket docker.service containerd.service; do
  load_state=$(systemctl show --property=LoadState --value "$unit")
  if [[ "$load_state" != not-found ]]; then
    systemctl stop "$unit"
  fi
done
check_paths

for path in "${paths[@]}"; do
  rm -rf --one-file-system --preserve-root=all -- "$path"
done

echo "Old data removed. Docker/containerd remain stopped."
echo "Start fresh Docker with: sudo systemctl start docker.socket docker.service"
echo "This is logical deletion, not a secure erase of SSD flash."
