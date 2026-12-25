#!/usr/bin/env bash

disk=$1
expected_size=$((100 * 1024 ** 3))
swap_partition=${disk}-part1
data_partition=${disk}-part2
folder=/mnt/forever
fstab_backup=/etc/fstab.before-forever

stop() {
    echo "STOP: $1"
    exit 1
}

restore_fstab_and_stop() {
    if cp "$fstab_backup" /etc/fstab; then
        systemctl daemon-reload
        stop "$1. The old /etc/fstab is back"
    else
        stop "$1. COULD NOT restore /etc/fstab, copy it from $fstab_backup before any restart"
    fi
}

check_system() {
    command -v mkfs.btrfs >/dev/null || stop "mkfs.btrfs is not installed"
    ! grep -q "$folder" /etc/fstab || stop "$folder is already in /etc/fstab"
    findmnt --verify >/dev/null || stop "/etc/fstab already has errors, fix those first"
    [[ $EUID == 0 ]] || stop "Run this with sudo"
}

check_disk_is_blank() {
    local type size mounts found
    [[ -n $disk ]] || stop "No disk given"
    [[ -b $disk ]] || stop "Not a disk device: $disk"

    type=$(lsblk -dno TYPE "$disk")
    [[ $type == disk ]] || stop "Expected a whole disk, got: $type"

    size=$(lsblk -dnbo SIZE "$disk")
    [[ $size == "$expected_size" ]] || stop "Expected $expected_size bytes, got: $size"

    mounts=$(lsblk -nro MOUNTPOINTS "$disk") || stop "Could not check for mounts"
    [[ -z $mounts ]] || stop "In use, mounted at: $mounts"

    found=$(wipefs "$disk") || stop "Could not check whether the disk is blank"
    [[ -z $found ]] || stop "Not blank, found: $found"

    echo "Safe to use: $disk ($(readlink -f "$disk"))"
}

format_disk() {
    sfdisk "$disk" <<LAYOUT || stop "sfdisk failed"
label: gpt
size=4GiB, type=swap
type=linux
LAYOUT
    udevadm settle

    mkswap -L forever-swap "$swap_partition" || stop "Formatting the swap failed"
    mkfs.btrfs -L forever-data "$data_partition" || stop "Formatting the data partition failed"

    udevadm trigger --settle "$swap_partition" "$data_partition"
    lsblk -f "$disk"
}

add_to_fstab() {
    local data_id swap_id
    data_id=$(blkid -s UUID -o value "$data_partition")
    swap_id=$(blkid -s UUID -o value "$swap_partition")
    [[ -n $data_id && -n $swap_id ]] || stop "Could not read the UUIDs"

    cp /etc/fstab "$fstab_backup" || stop "Could not back up /etc/fstab"
    mkdir -p "$folder" || restore_fstab_and_stop "Could not create $folder"

    cat >> /etc/fstab <<LINES || restore_fstab_and_stop "Could not write to /etc/fstab"
UUID=$data_id $folder btrfs defaults,nofail 0 0
UUID=$swap_id none swap defaults,nofail,x-systemd.device-timeout=10s 0 0
LINES
    findmnt --verify || restore_fstab_and_stop "/etc/fstab has errors"
}

turn_on() {
    systemctl daemon-reload && mount "$folder" && swapon -a ||
        restore_fstab_and_stop "Could not turn on the disk or swap"
    findmnt "$folder" || restore_fstab_and_stop "$folder is not mounted"
    swapon --show=NAME --noheadings | grep -qx "$(readlink -f "$swap_partition")" ||
        restore_fstab_and_stop "The swap is not on"
    swapon --show
}

main() {
    check_system
    check_disk_is_blank
    format_disk
    add_to_fstab
    turn_on
    echo "Done: $folder is mounted and the swap is on"
}

main
