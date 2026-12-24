#!/usr/bin/env bash

container="forever"
pool="forever-pool"
image="images:ubuntu/24.04"
network="foreverbr0"
folder="/mnt/forever"
source="$folder/incus"
gateway="10.77.0.1/24"
container_ip="10.77.0.10"
memory_limit="1GiB"
cpu_priority="3"
process_limit="2048"

snapshot_schedule="30 20 * * *"
snapshot_expiry="7d"
snapshot_pattern="nightly-{{ creation_date|date:'2006-01-02_15-04' }}"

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

verify_device() {
    local device=$1
    local key=$2
    local expected=$3
    local actual

    if ! actual=$(incus config device get "$container" "$device" "$key"); then
        stop "Could not read $device.$key on $container"
    fi
    if [[ $actual != "$expected" ]]; then
        stop "Expected $device.$key=$expected, got $actual"
    fi
}

set_config() {
    local key=$1
    local value=$2

    if ! incus config set "$container" "$key" "$value"; then
        stop "Failed to set $key=$value"
    fi
}
verify_config() {
    local key=$1
    local expected=$2
    local actual

    if ! actual=$(incus config get "$container" "$key"); then
        stop "Could not retrieve $key"
    fi

    if [[ $actual != "$expected" ]]; then
        stop "Expected $key=$expected, got $actual"
    fi
}

wait_for_network() {
    local attempt addresses

    for attempt in {1..30}; do
        if addresses=$(incus exec "$container" -- ip -4 -o addr show dev eth0) &&
            awk '$3 == "inet" {print $4}' <<< "$addresses" |
                cut -d/ -f1 | grep -Fxq -- "$container_ip"; then
            echo "Verified eth0 address: $container_ip"
            return 0
        fi

        echo "Waiting for $container_ip on eth0 ($attempt/30)"
        if (( attempt < 30 )); then
            sleep 2
        fi
    done

    stop "Could not verify $container_ip on $container after 30 checks. Inspect incus info $container."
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

if ! instances=$(incus list --format csv -c n); then
    stop "Could not list Incus instances"
fi
if grep -Fxq -- "$container" <<< "$instances"; then
    stop "Instance $container already exists"
fi
if ! incus image info "$image" >/dev/null; then
    stop "Could not retrieve image information for $image"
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

if ! incus init "$image" "$container" \
    --no-profiles \
    --storage "$pool" \
    -c security.privileged=false; then
    stop "Failed creating container"
fi

if ! incus config device add "$container" eth0 nic \
    network="$network" \
    name=eth0 \
    ipv4.address="$container_ip"; then
    stop "Failed to attach network interface"
fi

verify_device root pool "$pool"
verify_device root path "/"
verify_device eth0 network "$network"
verify_device eth0 ipv4.address "$container_ip"

verify_config security.privileged false

set_config limits.memory "$memory_limit"
set_config limits.memory.enforce hard
set_config limits.memory.swap false
set_config limits.cpu.priority "$cpu_priority"
set_config limits.processes "$process_limit"

verify_config limits.memory "$memory_limit"
verify_config limits.memory.enforce hard
verify_config limits.memory.swap false
verify_config limits.cpu.priority "$cpu_priority"
verify_config limits.processes "$process_limit"

set_config security.nesting true
verify_config security.nesting true
verify_config security.privileged false

set_config snapshots.expiry "$snapshot_expiry"
set_config snapshots.pattern "$snapshot_pattern"
set_config snapshots.schedule.stopped true
set_config snapshots.schedule "$snapshot_schedule"

verify_config snapshots.expiry "$snapshot_expiry"
verify_config snapshots.pattern "$snapshot_pattern"
verify_config snapshots.schedule.stopped true
verify_config snapshots.schedule "$snapshot_schedule"

set_config boot.autostart true
verify_config boot.autostart true

if ! incus start "$container"; then
    stop "Failed to start $container"
fi

wait_for_network
echo "$container started with nesting enabled and its expected IPv4 address."
echo "Autostart enabled. Snapshot schedule: $snapshot_schedule (expiry: $snapshot_expiry)."
