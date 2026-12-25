# VPS run: firewall, Incus and the container

Run these from the repo root on the Mac, one at a time, in this order. Each step has a check. **If a check does not match, stop there** and don't go on to the next step.

None of these commands restarts Docker or the VPS, or edits a live project. The firewall goes first, because Incus must not start a container without it.

Leave the pending VPS reboot for another day. If something breaks, there should be only one possible cause.

## 0. Before

Everything should be healthy, and the last line should be `exit 0`:

```bash
ssh forever-vps 'bash -s' < host/health.sh; echo "exit $?"
```

Save when each project last started, to prove later that none of them restarted. It should list every running container. If it lists nothing, stop, because the later check would pass without checking anything:

```bash
ssh forever-vps 'docker ps -q | xargs docker inspect -f "{{.Name}} {{.State.StartedAt}}" | sort' | tee ~/forever-before.txt
```

## 1. Firewall and its boot service

```bash
ssh forever-vps 'sudo install -m 755 /dev/stdin /usr/local/sbin/forever-firewall.sh' < host/firewall.sh
```

```bash
ssh forever-vps 'sudo install -m 644 /dev/stdin /etc/systemd/system/forever-firewall.service' < host/forever-firewall.service
```

```bash
ssh forever-vps 'sudo systemctl daemon-reload && sudo systemctl enable --now forever-firewall.service'
```

The message about a non-existent unit `incus.service` is expected, because Incus isn't installed yet.

**Check.** Expect `active`, then two `DOCKER-USER` rules for `foreverbr0`:

```bash
ssh forever-vps 'systemctl is-active forever-firewall; sudo iptables -S DOCKER-USER'
```

Then run `health.sh` again. The rules only match the container's network and port 2222, so nothing should change for the live projects.

**Undo:**

```bash
ssh forever-vps 'sudo systemctl disable --now forever-firewall.service'
```

```bash
ssh forever-vps 'sudo bash -s' < host/undo.sh
```

```bash
ssh forever-vps 'sudo rm /usr/local/sbin/forever-firewall.sh /etc/systemd/system/forever-firewall.service && sudo systemctl daemon-reload'
```

## 2. Incus 7.0 LTS

This uses `incus-base`, the version for containers only. The full `incus` package adds virtual machine support, which this project doesn't need, and the VPS disk is 75% full.

Get Zabbly's signing key. The fingerprint must be `4EFC 5906 96CB 15B8 7C73 A3AD 82CC 8797 C838 DCFD`:

```bash
ssh forever-vps 'curl -fsSL https://pkgs.zabbly.com/key.asc | sudo tee /etc/apt/keyrings/zabbly.asc | gpg --show-keys --with-fingerprint'
```

Add the package source:

```bash
printf 'Types: deb\nURIs: https://pkgs.zabbly.com/incus/lts-7.0\nSuites: noble\nComponents: main\nArchitectures: arm64\nSigned-By: /etc/apt/keyrings/zabbly.asc\n' | ssh forever-vps 'sudo tee /etc/apt/sources.list.d/zabbly-incus-lts-7.0.sources'
```

```bash
ssh forever-vps 'sudo apt-get update'
```

**Look before installing.** This only simulates. It lists packages that would be upgraded or removed:

```bash
ssh forever-vps 'apt-get install -s incus-base | grep -E "^Remv|^Inst [^ ]+ \[|newly installed"'
```

The rehearsal showed 14 new packages and one upgrade, `libevent`. The VPS showed 23 new packages and no upgrades. Stop if any `Remv` line appears, or if a line names `docker`, `containerd`, `runc` or `systemd`.

Install it:

```bash
ssh forever-vps 'sudo DEBIAN_FRONTEND=noninteractive apt-get install -y incus-base'
```

**Check.** No output from this one means no project restarted:

```bash
ssh forever-vps 'docker ps -q | xargs docker inspect -f "{{.Name}} {{.State.StartedAt}}" | sort' | diff ~/forever-before.txt -
```

Expect client and server version 7.0.2 or newer, then `active` twice. Incus only starts when it's first used, which is why the version comes first. If it says `activating`, wait a few seconds and run it again. It may suggest `incus admin init`. Don't run that, because `incus.sh` sets everything up:

```bash
ssh forever-vps 'sudo incus version; systemctl is-active forever-firewall incus'
```

**Undo:**

```bash
ssh forever-vps 'sudo apt-get purge -y incus-base incus-client'
```

```bash
ssh forever-vps 'sudo rm /etc/apt/sources.list.d/zabbly-incus-lts-7.0.sources /etc/apt/keyrings/zabbly.asc && sudo apt-get update'
```

The purge leaves an empty firewall table and a failed-service entry. Clear both:

```bash
ssh forever-vps 'sudo nft delete table inet incus; sudo systemctl reset-failed incus-lxcfs.service'
```

Don't run `apt autoremove` as part of this. It could remove packages that have nothing to do with Incus.

## 3. The container

```bash
ssh forever-vps 'sudo bash -s -- production hireflow' < host/incus.sh
```

`hireflow` is the VPS's hostname. The script stops if it doesn't match. It downloads the Ubuntu image, so it can take a few minutes. A message that the container has no network attached is expected, because the script attaches it straight after.

**Check.** Expect `RUNNING` at `10.77.0.10`, then `6442450944`, which is 6 GB:

```bash
ssh forever-vps 'sudo incus list; sudo incus exec forever -- cat /sys/fs/cgroup/memory.max'
```

Check the isolation. This only opens connections. Expect no `FAIL` lines:

```bash
ssh forever-vps 'sudo bash -s' < tests/isolation.sh
```

Don't run `tests/firewall-practice.sh` on the VPS. It adds temporary blocking rules.

**Docker inside the container.** The VPS has a different kernel from the practice VM, so test it here too. A snapshot first, so the container is clean again afterwards. `</dev/null` matters: without it, the command waits forever for settings to read:

```bash
ssh forever-vps 'sudo incus snapshot create forever before-docker-test </dev/null'
```

```bash
ssh forever-vps 'sudo incus exec forever -- sh -c "apt-get update -q && DEBIAN_FRONTEND=noninteractive apt-get install -y -q docker.io && docker run --rm hello-world" </dev/null'
```

Expect `Hello from Docker!`. Then go back to the clean container:

```bash
ssh forever-vps 'sudo incus snapshot restore forever before-docker-test && sudo incus snapshot delete forever before-docker-test'
```

**Undo.** This permanently deletes the container and everything in it. That's fine today, while it's empty, but not once your friend uses it:

```bash
ssh forever-vps 'sudo incus delete --force forever && sudo incus network delete foreverbr0 && sudo incus storage delete forever-pool'
```

Incus leaves its empty storage folder behind, and `incus.sh` refuses to run again until it's gone. After this, the last part should list nothing:

```bash
ssh forever-vps 'sudo btrfs subvolume delete /mnt/forever/incus && sudo rm /mnt/forever/.forever-subvolume; ls -A /mnt/forever'
```

## 4. After

Run `health.sh` and the project start times check from step 2 once more.

Port 2222 must still be closed to the internet. Expect `timed out`, because Oracle drops the connection silently:

```bash
nc -vz -G 5 "$(ssh -G forever-vps | awk '$1 == "hostname" {print $2}')" 2222 2>&1 | grep -oE 'timed out|refused|succeeded'
```

`refused` or `succeeded` means the connection got past Oracle, even if no SSH server is running in the container yet. If you see either, remove port 2222 from Oracle's security list straight away. Redirected connections skip the VPS's `INPUT` rules, so that list is the only thing protecting the port.

## Undoing everything

Go backwards: the undo for step 3, then 2, then 1. The rules from before are also saved on the VPS in `/root/iptables.before-forever`, to compare with. Don't load that file, because it would drop rules Docker added since.

## Later

- `unattended-upgrades` doesn't cover Zabbly's packages, so Incus security updates need `sudo apt-get install --only-upgrade incus-base` by hand.
