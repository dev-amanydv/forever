#!/usr/bin/env bash

disk=$1
expected_size=107374182400 # 100 GB

stop() {
    echo "STOP: $1"
    exit 1
}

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
