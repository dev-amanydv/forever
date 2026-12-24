#!/usr/bin/env bash

container="forever"
pool="forever-pool"
network="foreverbr0"
folder="/mnt/forever"
source="$folder/incus"

stop() {
    echo "STOP: $1" >&2
    exit 1
}

if [[ $EUID -ne 0 ]]; then
    stop "Needs root privileges"
fi

if ! mountpoint -q "$folder"; then
    stop "No mount point found"
fi

if ! fs=$(findmnt -n -o FSTYPE --mountpoint "$folder"); then
    stop "Could not determine filesystem type"
fi
if [[ $fs != "btrfs" ]]; then
    stop "Expected btrfs filesystem, found: $fs"
fi

if ! command -v incus > /dev/null; then
    stop "Incus is not installed"
fi

if ! command -v btrfs > /dev/null; then
    stop "btrfs-progs is not installed"
fi

if ! incus list >/dev/null 2>&1; then
    stop "Incus daemon is not listening"
fi

if incus storage show "$pool" > /dev/null 2>&1; then
    stop "Pool already exists"
fi

if [[ -e "$source" ]]; then
    stop "$source already exists"
fi

if ! btrfs subvolume create "$source"; then
    stop "Failed creating btrfs subvolume"
fi

if ! incus storage create "$pool" btrfs source="$source"; then
    stop "Failed to create incus storage pool"
fi

if ! incus storage show "$pool" &>/dev/null; then
    stop "Could not verify storage pool $pool"
fi




echo "All checks passed"