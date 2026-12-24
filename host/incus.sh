#!/usr/bin/env bash

container="forever"
pool="forever-pool"
network="foreverbr0"
folder="/mnt/forever"

stop() {
    echo "STOP: $1" >&2
    exit 1
}

if [[ $EUID -ne 0 ]]; then
    stop "Needs root privilage"
fi

if ! mountpoint -q "$folder"; then
    stop "No mount point found"
fi

fs=$(findmnt -n -o FSTYPE --mountpoint "$folder")
if ! fs=$(findmnt -n -o FSTYPE --mountpoint "$folder"); then
    stop "Could not determine filesystem type"
fi
if [[ $fs != "btrfs" ]]; then
    stop "Not a btrfs filesystem"
fi

if ! command -v incus; then
    stop "Incus is not installed"

if ! incus list >/dev/null 2>&1; then
    stop "Incus daemon is not listening"
echo "All checks passed"