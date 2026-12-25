# Decisions

Newest at the bottom. Add the date, the choice and the reason.

## 2026-12-22

**Incus container, not a plain user on the VPS.** She gets real `sudo` and Docker without getting root over the three live projects. It also allows resource limits and whole-machine snapshots.

**6 GB RAM limit.** Enough for an editor, Postgres, Redis, a backend and a frontend. It leaves about 2.8 GB spare for the live projects.

**Separate 100 GB disk, with 4 GB of it as swap.** If she fills her disk, the live projects are not affected. The swap is a cushion for the VPS, not for her container. With the 47 GB boot disk, the total is about 147 GB of Oracle's 200 GB free limit.

**Standard tools only.** An earlier idea was a custom `dost` command. Dropped, because it would teach something that exists nowhere else.

**Two ways in: SSH on port 2222 and a browser editor.** SSH is how real servers are used. The browser needs no setup and is light on a 4 GB laptop. Port 22 is already the VPS's own SSH.

**Cloudflare Tunnel and Access for the browser.** No open web ports, no change to the existing nginx, and an emailed login code instead of a password.

**Aman builds, Claude reviews.** The project is also for learning.

## 2026-12-23

**Lima for the practice VM.** It can attach a second disk for practising `disk.sh`, and the VM is described in a text file, so it is quick to delete and rebuild. UTM would also work but needs more manual steps. No built-in way to add a second disk was found in Multipass, and OrbStack machines share one kernel. Lima formats and mounts extra disks by default, so `format` and `mount` must be set to `false`.

## 2026-12-24

**A 10-second wait limit on the swap line in `fstab`.** `nofail` alone was not enough. In the practice VM, a missing disk held up SSH and other services for 90 seconds, because they start after swap. Docker on the VPS does too. With the limit, SSH was ready 12 seconds after boot.

**Resume interrupted Incus setup only for verified resources.** Match the data disk against fstab, record the Btrfs subvolume UUID, and identify the bridge and instance with user.forever. Stop on unmarked resources or changed running settings. Python's standard library handles JSON and IPv4 subnet comparisons in the Bash script.

**Incus 7.0 LTS from Zabbly, not Ubuntu's 6.0.0.** Docker could not start containers on 6.0.0. A security fix in `runc` clashes with the AppArmor rules that Incus used, giving `permission denied` on `ip_unprivileged_port_start`. Incus 6.0.6 and later drop those rules when nesting is on, and Ubuntu 24.04 only offers 6.0.0. The container stays unprivileged. Aman chose 7.0 LTS over 6.0 LTS. It is supported until June 2031 and needs kernel 6.12 or newer: the VPS runs 6.17, and the practice VM was moved to 7.0. The cost is trusting a package source outside Ubuntu. Not used: an older `runc`, a privileged container, or turning AppArmor off.

**Stop the container before upgrading Incus from Ubuntu's package to Zabbly's.** The program moves to a new folder, so a container started by the old version cannot report that it has stopped, and `incus restart` waits forever. A first install of 7.0 is not affected.

**The container's firewall rules use their own chains, connected through `INPUT` and Docker's `DOCKER-USER`.** Docker checks `DOCKER-USER` first and does not change what is in it, so the rules survive a Docker restart. `host/undo.sh` deletes these chains by name. It does not load the saved copy, because that would also drop rules Docker added later. Only IPv4 rules are needed, because Incus turns IPv6 off on this network.

**No firewall, no container.** Incus requires `forever-firewall.service`, so if the rules fail at boot, the container stays off instead of running unprotected. Only her machine is affected. The live projects run in Docker, which does not depend on it.

## 2026-12-25

**`health.sh` does not watch khata.** khata has run on the VPS since 2026-12-24, in `khata-khata-web-1`, `khata-khata-api-1` and `khata-backup-1`. Aman chose on 2026-12-25 to leave it out. It does not clash with this project's network or port 2222. A clean `health.sh` says nothing about khata.

**`incus-base` on the VPS, not the full `incus` package.** It is the same Incus for containers only. It adds 14 packages instead of about 100, because it leaves out virtual machine support, and the VPS disk is 75% full. The practice VM has the full package. Docker inside the container works with both.
