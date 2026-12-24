# Progress

Last updated: 2026-12-24

## Now

**Phase 1, step 2: `host/incus.sh`.** Not started. Learn Incus by hand in the practice VM first, then write the script.

- [ ] Network `10.77.0.0/24`, IPv4 only, fixed address for the container
- [ ] Unprivileged Ubuntu 24.04 container, stored on `/mnt/forever`
- [ ] Limits: 6 GB RAM, no use of the VPS's swap, lower CPU priority, a process limit
- [ ] Nesting for Docker, start on boot, nightly snapshots kept 7 days
- [ ] Checkpoint: Docker runs inside it

The practice VM has 3 GB RAM, so use a smaller memory limit there.

## Next

- Phase 2: `host/firewall.sh` and `host/undo.sh`

## Done

- `host/disk.sh`: ran on the VPS on 2026-12-24. The 100 GB disk is now 4 GB swap (`forever-swap`) and 96 GB btrfs (`forever-data`) at `/mnt/forever`, both in `/etc/fstab`. The old file is saved on the VPS as `/etc/fstab.before-forever`. No container restarted, and `health.sh` was clean afterwards. It refuses to run again. Not yet tested on the VPS: mounting after a restart, which the pending reboot will show.

  To test it in the practice VM, from the repo root:

  ```bash
  limactl shell --workdir / practice sudo bash -s -- /dev/disk/by-path/virtio-pci-0000:00:07.0 < host/disk.sh
  ```
- Practice VM: Lima, Ubuntu 24.04 ARM, 2 cores, 3 GB RAM, with a blank 100 GB disk. Config in `practice/lima.yaml`. Go inside with `limactl shell practice`, stop it with `limactl stop practice`.
- `host/health.sh`: checks memory, disk, the expected containers and the three APIs. Exits `0` if all is fine, `1` if not. Tested on the VPS with healthy and failing cases. Update the `expected` list when a container is added or renamed. Run it from the repo root:

  ```bash
  ssh forever-vps 'bash -s' < host/health.sh
  ```

  firstreport has no health route at the common paths, so the script expects `404` from `/`. That shows nginx and the app both answer, but not that its database works.
- `forever-vps` SSH alias added on the Mac and tested.
- Read-only check of the VPS: Ubuntu 24.04, ARM, 2 cores, 12 GB RAM, no swap.
- 100 GB volume created and attached to the VPS.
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
