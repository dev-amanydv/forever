#!/usr/bin/env bash

container="forever"
pool="forever-pool"
network="foreverbr0"
folder="/mnt/forever"
source="$folder/incus"
gateway="10.77.0.1/24"
container_ip="10.77.0.10"


stop() {
    echo "STOP: $1" >&2
    exit 1
}
verify_network() {
    local key=$1
    local expected=$2
    local actual

    if ! actual=$(incus network get "$network" "$key"); then
        stop "Could not retrieve $key"
    fi

    if [[ $actual != "$expected" ]]; then
        stop "Expected $key=$expected, got $actual"
    fi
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

if ! command -v ip &>/dev/null; then
    stop "ip is not executable"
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

if incus network show "$network" &>/dev/null; then
    stop "network already exists"
fi

if ip link show "$network" &>/dev/null; then
    stop "Interface $network already exists"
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

if ! incus network create "$network" \
    ipv4.address="$gateway" \
    ipv4.nat=true \
    ipv6.address=none; then
    stop "Failed creating network"
fi

verify_network ipv4.address "$gateway"
verify_network ipv4.nat true
verify_network ipv6.address none






echo "All checks passed"