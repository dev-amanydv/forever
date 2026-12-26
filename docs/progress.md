# Progress

Last updated: 2026-12-26

## Now

**Phases 1 and 2 are finished on the VPS. Phase 3, her machine: `container/bootstrap.sh` ran on the VPS on 2026-12-25, and Aman can log in. Phase 4, access: the browser editor and SSH on port 2222 both work from outside. So do the login pages for `preview` and `forever`. Next is Phase 5, the handover.** Aman asked Claude to write the script. It takes 3 to 6 minutes and needs her username as an argument, so her name is not in the repo.

Passed in the practice VM on 2026-12-25:

- [x] Her account: UID 1000, no password, `sudo` and `docker` without one. The image's `ubuntu` account is gone
- [x] SSH: the right key gets in. An unknown key, root and password login are refused
- [x] Docker with compose, Node 26, Python, code-server, Caddy and the basic tools
- [x] A small Node app published through Caddy, Postgres in compose reached with `psql`, and `npm install`
- [x] Only ports 22 and 80 are open to the network. code-server only listens inside the container
- [x] Everything comes back after a container restart
- [x] A second run changes nothing and restarts nothing

Done on the VPS on 2026-12-25:

- [x] `bootstrap.sh` with her real username. `tests/machine.sh` passes, also after a container restart, and `tests/isolation.sh` passes
- [x] No project restarted, `health.sh` is clean, and port 2222 still times out from the internet
- [x] Snapshot `clean-install`, which never expires. It holds no SSH keys

SSH on the VPS:

- [x] Aman's temporary public key is in the container, added after the `clean-install` snapshot. Remove it at handover
- [x] On the VPS, SSH refuses root, an unknown key and password login
- [x] Aman logged in with the key on 2026-12-25, through the VPS, so port 2222 stays closed:

  ```bash
  ssh -J forever-vps USERNAME@10.77.0.10
  ```

**Phase 4, access, is next.** The Cloudflare tunnel and login come first, because they need no open port. The login rule must exist before the tunnel points at code-server. Then port 2222 in Oracle's security list.

Done on 2026-12-25:

- [x] Cloudflare Zero Trust (Free plan), with emailed codes turned on
- [x] Access application for `dev.amanydv.in`: only Aman's email, only the emailed code, 24-hour sessions
- [x] `cloudflared` is installed in the VPS container by `bootstrap.sh`. It stays off until it has a token. All checks pass and no project restarted
- [x] Tested in the practice VM with a made-up token: it reaches Cloudflare, runs without root, and the token shows in neither the process list nor the log

Still to do:

- [x] Aman created the tunnel and put its token in the container. It is connected, and all 41 machine checks pass
- [ ] Rotate the tunnel's token before handover: the first one was pasted in a chat. In Cloudflare: the tunnel's Overview tab, **Rotate token**, with "Also disconnect existing replicas". Then store the new one, run on the Mac:

  ```bash
  printf 'Paste the token, then press Enter: '; read -rs line; echo; echo "$line" | grep -oE 'eyJ[A-Za-z0-9+/_=-]+' | head -1 | ssh forever-vps 'sudo incus exec forever -- tee /etc/cloudflared/token | wc -c'; unset line
  ```

  It prints a number over 150. Then restart the tunnel, which should print `"status":200`:

  ```bash
  ssh forever-vps 'sudo incus exec forever -- sh -c "systemctl restart cloudflared; curl -sS http://127.0.0.1:20241/ready"'
  ```

- [x] `dev.amanydv.in` points at `http://localhost:8080`, with the tunnel's own login check ("Protect with Access") on. Without a login, every page tried goes to the login page
- [x] Aman logged in with the emailed code on 2026-12-25. The editor and its terminal work
- [ ] In a private window, another email address gets no code
- [x] TCP 2222 is open in Oracle's security list. From outside, it reaches the container and nothing else. An unknown key, root, the VPS's own user and password login are refused
- [x] Of 26 common ports tried from outside, only 22, 80, 443 and 2222 are open
- [x] Aman logged in from the Mac through port 2222
- [x] `preview.amanydv.in` points at port 3000 and `forever.amanydv.in` at Caddy on port 80. They share the Access application, rule and AUD tag of `dev`, and the tunnel checks the login for all three. Without a login, every page tried goes to the login page
- [x] Aman opened `forever` after logging in
- [x] Aman opened the todo app at `preview.amanydv.in` on 2026-12-25. At `dev.amanydv.in/proxy/3000/` it is a blank page, because its files are asked for at `/assets/`, which is the editor's address there
- [ ] At handover, add her email to the Access policy

**Phase 5, the handover, is next.** Aman removed the examples from the VPS container on 2026-12-25, and they are gone from the repo too. One guide replaces them:

- [x] `docs/containers.md`: how to run Redis, Postgres and MongoDB from the browser editor, and the link for each. Aman asked Claude to write it
- [x] Tested in the practice VM on 2026-12-25: the start commands, the links from Node, from another container and through an SSH tunnel, and that data survives removing the containers. Not tested on the VPS. The passwords in it are only the word `example`, for databases that can't be reached from outside
- [x] The todo containers and their volume `todo_data` were removed from the VPS container on 2026-12-25, so ports 3000 and 5433 are free. No project restarted, and `health.sh` was clean before and after. The unused image `todo-app` and network `todo_default` are still there
- [x] The guide also covers SSH from her Windows laptop. She gets a ready-made key and uses the full `ssh -p 2222 -i ~/private-key` command, with `-L` for the containers. Tested in the practice VM on 2026-12-25 from Linux, with a passphrase, the tunnel and `scp`
- [x] The guide has three sections, in the order Aman chose: create containers, use them in the web IDE, use them from her own laptop over SSH. The web IDE steps were checked on screen in the practice VM on 2026-12-25
- [ ] Follow the guide's laptop section on a real Windows laptop. It is not tested there
- [x] Aman made her key on 2026-12-26, with a passphrase, and its public half is in her machine. Port 2222 accepts it, and the VPS's own SSH refuses it. `health.sh` was clean before and after
- [x] Aman logged in with her key on 2026-12-26
- [ ] Send her the key, as in step 4 below
- [x] `docs/about-this-machine.md`: what this project is and how it fits together, with a notice at the top to use ChatGPT to understand it. Aman asked Claude to write it. It is in her home folder since 2026-12-26. After changing it in the repo, copy it there again

Making her key, on the Mac. Keep it outside this repo.

1. Make the key, with a passphrase:

   ```bash
   ssh-keygen -t ed25519 -f ~/private-key -C her-laptop
   ```

2. Add the public half to her machine, with her username in place of `USERNAME`:

   ```bash
   ssh forever-vps 'sudo incus exec forever -- sh -c "cat >> /home/USERNAME/.ssh/authorized_keys"' < ~/private-key.pub
   ```

3. Test the command she will use, with the real username and address:

   ```bash
   ssh -p 2222 -o IdentitiesOnly=yes -i ~/private-key USERNAME@SERVER_ADDRESS
   ```

   `IdentitiesOnly` makes sure the Mac doesn't log in with another key.

4. Send her `private-key`, her username and the address. Send the passphrase another way. Once it works for her, delete the key from the chat and from the Mac.

Still to do:

- [x] She gets the guide as `containers.md` in her home folder, copied there on 2026-12-26. After changing it in the repo, copy it there again
- [ ] Add the public names to the tunnel, starting with `todo.amanydv.in` to `http://localhost:80`. These have no login on purpose
- [ ] `welcome/`: the page at `forever.amanydv.in` with Aman's note. The note stays out of the repo
- [ ] Rehearse on a slow laptop, take an Oracle volume backup, then a `handover` snapshot

The `clean-install` snapshot is from before the tunnel and the SSH key. After going back to it, run `bootstrap.sh` again, then add the key and the token.

The practice VM was deleted on 2026-12-26, so every practice VM command in this file needs it rebuilt first (see **Done**). The old `before-docker` snapshot went with it.

To test it in a rebuilt practice VM, take a `before-docker` snapshot of the clean container first. To go back to clean Ubuntu and run it:

```bash
limactl shell --workdir / practice sudo incus snapshot restore forever before-docker
```

```bash
limactl shell --workdir / practice sudo incus exec forever -- bash -s -- testuser < container/bootstrap.sh
```

Then check the result. This works the same on the VPS:

```bash
limactl shell --workdir / practice sudo incus exec forever -- bash -s -- testuser < tests/machine.sh
```

`docs/vps-run.md` was run on the VPS on 2026-12-25, every step. The container `forever` runs at `10.77.0.10` on Incus 7.0.2, with a 6 GB limit and nightly snapshots at 20:30 UTC, which is 02:00 IST. `bootstrap.sh` has run in it since.

- Isolation: 34 checks pass, including Oracle's metadata service. One is skipped because `khata-backup-1` has nothing listening on its port
- Docker ran inside the container on the VPS's 6.17 kernel. The container was then restored to its clean state
- No project restarted, the existing firewall rules did not change, and `health.sh` was clean
- Port 2222 times out from the internet, as it should
- Running `host/incus.sh` a second time changed nothing

The guide and every undo were rehearsed first on a throwaway VM set up like the VPS. After the undo, its firewall rules were identical to the start.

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

**Phase 2: isolation.** `host/firewall.sh` and `host/undo.sh` are written and pass in the practice VM. `firewall.sh` runs on the VPS since 2026-12-25. In the practice VM, run them, then the checks:

```bash
limactl shell --workdir / practice sudo bash -s < host/firewall.sh
```

```bash
limactl shell --workdir / practice sudo bash -s < tests/firewall-practice.sh
```

`tests/firewall-practice.sh` adds the VPS's reject rules, a stand-in project and an outside computer, then removes them. Also tested: running twice changes nothing, undo restores the earlier rules, the rules survive a Docker restart, and weakened rules make the checks fail.

`tests/isolation.sh` checks the same isolation without adding any rules, so it is the one to use on the VPS. It fails when the rules are removed. It skips more addresses while compose projects run in the container, because Docker uses the same private ranges on both sides. The firewall blocks those ranges either way.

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
- [x] VPS run, all steps of `docs/vps-run.md`
- [x] The first nightly snapshot on the VPS appeared on 2026-12-25 and expires after 7 days. Seen on 2026-12-26
- [ ] After the VPS's pending reboot, check that the firewall, Incus and the container come back. This worked on the throwaway VM
- [ ] Keep port 2222 closed in Oracle's security list until key-only SSH is tested in Phase 4. The forwarding rule is already in `host/firewall.sh`

## Done

- `host/disk.sh`: ran on the VPS on 2026-12-24. The 100 GB disk is now 4 GB swap (`forever-swap`) and 96 GB btrfs (`forever-data`) at `/mnt/forever`, both in `/etc/fstab`. The old file is saved on the VPS as `/etc/fstab.before-forever`. No container restarted, and `health.sh` was clean afterwards. It refuses to run again. Not yet tested on the VPS: mounting after a restart, which the pending reboot will show.

  To test it in the practice VM, from the repo root:

  ```bash
  limactl shell --workdir / practice sudo bash -s -- /dev/disk/by-path/virtio-pci-0000:00:07.0 < host/disk.sh
  ```
- Practice VM: Lima, Ubuntu 24.04 ARM, 2 cores, 3 GB RAM, with a blank 100 GB disk. **Deleted on 2026-12-26**, with its data disk and Lima's download cache, which freed about 12 GB on the Mac. Lima is still installed and the config is in `practice/lima.yaml`. To rebuild an empty one, from the repo root:

  ```bash
  limactl disk create practice-data --size 100GiB --format raw
  ```

  ```bash
  limactl start --name practice practice/lima.yaml
  ```

  Then set it up again with the scripts in `host/`. Go inside with `limactl shell practice`, stop it with `limactl stop practice`.
- `host/health.sh`: checks memory, the main disk, the data disk and swap, the expected containers and the three APIs. Exits `0` if all is fine, `1` if not. Tested on the VPS with healthy and failing cases. The data disk check was added on 2026-12-25, because a missing disk leaves no failed service. It was clean on the VPS, and in the practice VM it caught a missing, wrong or read-only disk and swap being off. Update the `expected` list when a container is added or renamed. It does not watch khata, see `docs/decisions.md`. Run it from the repo root:

  ```bash
  ssh forever-vps 'bash -s' < host/health.sh
  ```

  firstreport has no health route at the common paths, so the script expects `404` from `/`. That shows nginx and the app both answer, but not that its database works.
- `forever-vps` SSH alias added on the Mac and tested.
- Read-only check of the VPS: Ubuntu 24.04, ARM, 2 cores, 12 GB RAM, no swap.
- 100 GB volume created and attached to the VPS.
- firstreport database backed up to `~/forever-backups` on the Mac. The file reads back without errors, but has not been test-restored.

**Code cleanup, 2026-12-25.** All scripts are split into small named functions, with no comments. The reasons behind the unusual parts are at the end of `docs/decisions.md`. Tested again afterwards:

- [x] `disk.sh` formatted a blank 100 GB disk in a throwaway VM, which came back after a restart. It refused every wrong disk
- [x] The firewall rules and the container's settings are identical before and after
- [x] All checks pass in the practice VM and on the VPS, and still fail when something is broken on purpose

The VPS still has the older copies of `firewall.sh` and its service file. They do the same, so they only need replacing when the rules change.

## Open

- [ ] Confirm Mumbai is the Oracle home region, and that no other volumes count towards the 200 GB free limit
- [ ] hireflow and excali are not backed up
- [x] excali's ports 8001 and 9001 listen on all interfaces, but neither can be reached from outside. Checked from the Mac on 2026-12-25
- [ ] The VPS has a reboot pending. Do it separately from this project's changes
- [ ] `hireflow-agent` uses about 746 MB of its 768 MB limit
- [ ] The `shared-redis` password is written in its health check command, so anyone who can run `docker inspect` can read it. Consider changing it, separately from this project
- [ ] The VPS boot disk went from 64% to 69% full between 2026-12-22 and 2026-12-23, and was 75% full on the morning of 2026-12-25. Later that day it was 62%, so old images seem to have been cleaned up. `health.sh` fails at 85%. khata added about 1.8 GB of images. Likely cause: each firstreport deploy leaves an old ~1 GB image behind. Docker reports about 10 GB of images as reclaimable. Aman decides which rollback images to keep
- [x] She is learning React and Node. Aman confirmed it on 2026-12-25
