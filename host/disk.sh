#!/usr/bin/env bash

disk=$1
expected_size=107374182400 # 100 GB
folder=/mnt/forever
backup=/etc/fstab.before-forever

stop() {
    echo "STOP: $1"
    exit 1
}

if ! command -v mkfs.btrfs > /dev/null; then
    stop "mkfs.btrfs is not installed"
fi

if grep -q "$folder" /etc/fstab; then
    stop "$folder is already in /etc/fstab"
fi

if ! findmnt --verify > /dev/null; then
    stop "/etc/fstab already has errors, fix those first"
fi

if [[ $EUID -ne 0 ]]; then
    stop "Run this with sudo"
fi

if [[ -z $disk ]]; then
    stop "No disk given"
fi

if [[ ! -b $disk ]]; then
    stop "Not a disk device: $disk"
fi

type=$(lsblk -dno TYPE "$disk")
if [[ $type != "disk" ]]; then
    stop "Expected a whole disk, got: $type"
fi

size=$(lsblk -dnbo SIZE "$disk")
if [[ $size != "$expected_size" ]]; then
    stop "Expected $expected_size bytes, got: $size"
fi

if ! mounts=$(lsblk -nro MOUNTPOINTS "$disk"); then
    stop "Could not check for mounts"
fi
if [[ -n $mounts ]]; then
    stop "In use, mounted at: $mounts"
fi

if ! found=$(wipefs "$disk"); then
    stop "Could not check whether the disk is blank"
fi
if [[ -n $found ]]; then
    stop "Not blank, found: $found"
fi

echo "Safe to use: $disk ($(readlink -f "$disk"))"

if ! sfdisk "$disk" <<LAYOUT; then
    label: gpt
    size=4GiB, type=swap
    type=linux
LAYOUT
        stop "sfdisk failed"
fi

udevadm settle

if ! mkswap -L forever-swap "${disk}-part1" || ! mkfs.btrfs -L forever-data "${disk}-part2"; then
    stop "formating failed"
fi

udevadm trigger --settle "${disk}-part1" "${disk}-part2"
lsblk -f "$disk"


data_id=$(blkid -s UUID -o value "${disk}-part2")
swap_id=$(blkid -s UUID -o value "${disk}-part1")
if [[ -z $data_id || -z $swap_id ]]; then
    stop "Could not read the UUIDs"
fi

if ! cp /etc/fstab "$backup"; then
    stop "Could not back up /etc/fstab"
fi

undo() {
    if cp "$backup" /etc/fstab; then
        systemctl daemon-reload
        stop "$1. The old /etc/fstab is back"
    else
        stop "$1. COULD NOT restore /etc/fstab, copy it from $backup before any restart"
    fi
}

if ! mkdir -p "$folder"; then
    undo "Could not create $folder"
fi

if ! cat >> /etc/fstab <<LINES; then
UUID=$data_id $folder btrfs defaults,nofail 0 0
UUID=$swap_id none swap defaults,nofail,x-systemd.device-timeout=10s 0 0
LINES
    undo "Could not write to /etc/fstab"
fi

if ! findmnt --verify; then
    undo "/etc/fstab has errors"
fi

if ! systemctl daemon-reload || ! mount "$folder" || ! swapon -a; then
    undo "Could not turn on the disk or swap"
fi

if ! findmnt "$folder"; then
    undo "$folder is not mounted"
fi
if ! swapon --show=NAME --noheadings | grep -qx "$(readlink -f "${disk}-part1")"; then
    undo "The swap is not on"
fi

swapon --show
echo "Done: $folder is mounted and the swap is on"
