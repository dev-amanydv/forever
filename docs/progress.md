# Progress

Last updated: 2026-12-24

## Now

**Phase 1, step 1: `host/disk.sh`.** Part 1 is written (by Claude, at Aman's request) and tested in the practice VM. Aman is writing part 2. It has not run on the VPS.

- [x] Part 1, safety checks only, changes nothing: takes the disk as an argument, and stops unless it is a whole disk, exactly 100 GB, unmounted and blank
- [ ] Part 2, the changes, written by Aman:
  - [x] Split the disk: 4 GB and 96 GB
  - [x] Format: swap `forever-swap` and btrfs `forever-data`. Works in the practice VM
  - [x] Mount at every boot through `/etc/fstab`, at `/mnt/forever` (this step written by Claude, at Aman's request). If a step after the backup fails, the script puts the old `fstab` back. Tested in the practice VM with success and failure cases, and a restart
- [x] Practice VM: start it with the disk missing. It starts, but with `nofail` alone, SSH and other services waited 90 seconds for the missing swap. Docker on the VPS also starts after swap. The swap line now has `x-systemd.device-timeout=10s`, and SSH was ready 12 seconds after boot
- [x] `btrfs-progs` installed on the VPS on 2026-12-24, approved by Aman. `health.sh` was identical before and after, and no container restarted
- [ ] Run it on the VPS with the disk's `/dev/disk/by-id/scsi-...` path, with `host/health.sh` before and after
- [x] Claude reviewed it for the VPS. The real disk is 100 GB, unmounted, and `wipefs` finds nothing on it

Run it in the practice VM from the repo root:

```bash
limactl shell --workdir / practice sudo bash -s -- /dev/disk/by-path/virtio-pci-0000:00:07.0 < host/disk.sh
```

Differences between the two machines (checked 2026-12-23):

| | Practice VM | VPS |
|---|---|---|
| Blank disk today | `vdb` | `sdb` |
| Size in bytes | 107374182400 | 107374182400 |
| `/dev/disk/by-id/` | Does not exist | Exists, use this one |
| `mkfs.btrfs` | Installed | Installed |
| `sgdisk` | Installed | **Not installed**, so use `sfdisk` or `parted` |

## Next

- Phase 1, step 2: `host/incus.sh`

## Done

- Practice VM: Lima, Ubuntu 24.04 ARM, 2 cores, 3 GB RAM, with a blank 100 GB disk. Config in `practice/lima.yaml`. Go inside with `limactl shell practice`, stop it with `limactl stop practice`.
- `host/health.sh`: checks memory, disk, the expected containers and the three APIs. Exits `0` if all is fine, `1` if not. Tested on the VPS with healthy and failing cases. Update the `expected` list when a container is added or renamed. Run it from the repo root:

  ```bash
  ssh forever-vps 'bash -s' < host/health.sh
  ```

  firstreport has no health route at the common paths, so the script expects `404` from `/`. That shows nginx and the app both answer, but not that its database works.
- `forever-vps` SSH alias added on the Mac and tested.
- Read-only check of the VPS: Ubuntu 24.04, ARM, 2 cores, 12 GB RAM, no swap.
- 100 GB volume created and attached to the VPS. It has no partitions or filesystem, and its first 256 MB is blank. **Not formatted yet.**
- firstreport database backed up to `~/forever-backups` on the Mac. The file reads back without errors, but has not been test-restored.

## Open

- [ ] Confirm Mumbai is the Oracle home region, and that no other volumes count towards the 200 GB free limit
- [ ] hireflow and excali are not backed up
- [ ] excali's ports 8001 and 9001 listen on all interfaces and may be public. Check Oracle's security list
- [ ] The VPS has a reboot pending. Do it separately from this project's changes
- [ ] `hireflow-agent` uses about 746 MB of its 768 MB limit
- [ ] The `shared-redis` password is written in its health check command, so anyone who can run `docker inspect` can read it. Consider changing it, separately from this project
- [ ] The VPS boot disk went from 64% to 69% full between 2026-12-22 and 2026-12-23, about 14 GB left. Likely cause: each firstreport deploy leaves an old ~1 GB image behind. Docker reports about 10 GB of images as reclaimable. Aman decides which rollback images to keep
- [ ] Find out what she is learning now. Assuming React and Node until then
