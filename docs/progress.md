# Progress

Last updated: 2026-12-25

## Now

**Ready for the VPS run. Follow `docs/vps-run.md`.** The whole guide, with every undo, was rehearsed on 2026-12-25 on a throwaway VM set up like the VPS: same hostname, UTC, the same reject rules, Docker from Docker's own packages. After the undo the firewall rules were identical to the start, and the stand-in project never restarted. Not the same as the VPS: the kernel (7.0 there, 6.17 on the VPS) and the metadata service, which only exists at Oracle.

`host/incus.sh`, `host/firewall.sh` and the boot service pass every planned test in the practice VM, on Incus 7.0.2 and kernel 7.0. None of them has run on the VPS.

Offline tests, from the repo root:

```bash
python3 tests/incus-replay.py
```

Set up the container. Running it again should change nothing:

```bash
limactl shell --workdir / practice sudo bash -s -- practice < host/incus.sh
```

Check the address, DNS, limits and Docker, once `docker.io` is installed inside the container:

```bash
limactl shell --workdir / practice sudo bash -s < tests/incus-practice.sh
```

The script refuses resources it did not label. Inspect those first, and do not delete existing data to retry. Production mode needs the expected hostname as a second argument.

Passed in the practice VM:

- [x] Network `10.77.0.0/24`, IPv4 only, fixed address for the container
- [x] Unprivileged Ubuntu 24.04 container, stored on `/mnt/forever`
- [x] Limits: memory (1 GB in practice, 6 GB on the VPS), no swap, lower CPU priority, a process limit
- [x] Nesting for Docker
- [x] Start on boot
- [x] Checkpoint: Docker runs inside it
- [x] A second run of `host/incus.sh` on Incus 7.0 changes nothing
- [x] Restoring the `before-docker` snapshot
- [x] The container works behind the VPS's firewall rules, with Docker also on the host, once `host/firewall.sh` has run
- [x] Boot with the data disk missing, tested on 2026-12-25 by detaching it from the VM:
  - The VM boots, and SSH and Docker work. Missing swap delays boot by 10 seconds. The wait for the data disk, 90 seconds, runs in the background
  - Incus starts, marks the pool `UNAVAILABLE` and leaves the container off. Starting it by hand and running `host/incus.sh` both refuse, and nothing is written to the empty `/mnt/forever`
  - If the disk arrives late, Incus finds it within a minute and starts the container by itself. After a normal restart, everything passes again
  - Not tested: the disk disappearing while the container is running
- [x] A scheduled snapshot appears by itself, tested on 2026-12-25 by moving the schedule a minute ahead. It was named `nightly-2026-12-25_12-48`, expires after 7 days, and the container kept running. Incus reads the schedule in the machine's local time. The 02:00 schedule is back

**On the VPS, `host/firewall.sh` must run before `host/incus.sh`.** A read-only check on 2026-12-24 showed that its firewall would block the container in two places:

- `INPUT` ends with a rule that rejects everything not listed. The container could not ask the VPS for an address (UDP port 67) or for DNS (port 53).
- `FORWARD` drops by default and also ends with a reject rule. The container could not reach the internet.

Both were reproduced in the practice VM on 2026-12-24 by adding the VPS's reject rules: no address, no DNS, no internet.

With Docker on the host, a restart also changes `FORWARD` in the practice VM from `ACCEPT` to `DROP`, which cuts off the container's internet without any reject rule. So `host/firewall.sh` must allow the container's traffic explicitly. Incus has its own allow rules in nftables, but they cannot override a drop or reject in another table.

## Next

**Phase 2: isolation.** `host/firewall.sh` and `host/undo.sh` are written and pass in the practice VM. They have not run on the VPS. Run them, then the checks:

```bash
limactl shell --workdir / practice sudo bash -s < host/firewall.sh
```

```bash
limactl shell --workdir / practice sudo bash -s < tests/firewall-practice.sh
```

`tests/firewall-practice.sh` adds the VPS's reject rules, a stand-in project and an outside computer, then removes them. Also tested: running twice changes nothing, undo restores the earlier rules, the rules survive a Docker restart, and weakened rules make the checks fail.

`tests/isolation.sh` checks the same isolation without adding any rules, so it is the one to use on the VPS. It fails when the rules are removed.

`host/forever-firewall.service` applies the rules at every boot, after Docker and before Incus. To install it in the practice VM:

```bash
limactl shell --workdir / practice sudo install -m 755 /dev/stdin /usr/local/sbin/forever-firewall.sh < host/firewall.sh
```

```bash
limactl shell --workdir / practice sudo install -m 644 /dev/stdin /etc/systemd/system/forever-firewall.service < host/forever-firewall.service
```

```bash
limactl shell --workdir / practice sudo sh -c 'systemctl daemon-reload && systemctl enable --now forever-firewall.service'
```

After changing `firewall.sh`, install it again and run `systemctl reload forever-firewall`. Use `reload`, because `restart` also restarts Incus.

Tested in the practice VM: the rules return after a restart, and stopping Docker does not stop Incus. If the firewall fails at boot, Incus does not start, so the container stays off. To recover, fix the firewall, then run `systemctl reset-failed` and `systemctl start forever-firewall incus.socket incus`, or restart the machine.

- [x] Walked through `firewall.sh` rule by rule with Aman on 2026-12-25. Nothing needed changing. Aman has not explained it back yet
- [ ] Run `docs/vps-run.md` on the VPS
- [ ] Keep port 2222 closed in Oracle's security list until key-only SSH is tested in Phase 4. The forwarding rule is already in `host/firewall.sh`

## Done

- `host/disk.sh`: ran on the VPS on 2026-12-24. The 100 GB disk is now 4 GB swap (`forever-swap`) and 96 GB btrfs (`forever-data`) at `/mnt/forever`, both in `/etc/fstab`. The old file is saved on the VPS as `/etc/fstab.before-forever`. No container restarted, and `health.sh` was clean afterwards. It refuses to run again. Not yet tested on the VPS: mounting after a restart, which the pending reboot will show.

  To test it in the practice VM, from the repo root:

  ```bash
  limactl shell --workdir / practice sudo bash -s -- /dev/disk/by-path/virtio-pci-0000:00:07.0 < host/disk.sh
  ```
- Practice VM: Lima, Ubuntu 24.04 ARM, 2 cores, 3 GB RAM, with a blank 100 GB disk. Config in `practice/lima.yaml`. Go inside with `limactl shell practice`, stop it with `limactl stop practice`.
- `host/health.sh`: checks memory, the main disk, the data disk and swap, the expected containers and the three APIs. Exits `0` if all is fine, `1` if not. Tested on the VPS with healthy and failing cases. The data disk check was added on 2026-12-25, because a missing disk leaves no failed service. It was clean on the VPS, and in the practice VM it caught a missing, wrong or read-only disk and swap being off. Update the `expected` list when a container is added or renamed. It does not watch khata, see `docs/decisions.md`. Run it from the repo root:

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
- [ ] The VPS boot disk went from 64% to 69% full between 2026-12-22 and 2026-12-23, and was 75% full on 2026-12-25, about 12 GB left. `health.sh` fails at 85%. khata added about 1.8 GB of images. Likely cause: each firstreport deploy leaves an old ~1 GB image behind. Docker reports about 10 GB of images as reclaimable. Aman decides which rollback images to keep
- [ ] Find out what she is learning now. Assuming React and Node until then
