# Decisions

Newest at the bottom. Add the date, the choice and the reason.

## 2026-12-22

**Incus container, not a plain user on the VPS.** She gets real `sudo` and Docker without getting root over the three live projects. It also allows resource limits and whole-machine snapshots.

**6 GB RAM limit.** Enough for an editor, Postgres, Redis, a backend and a frontend. It leaves about 2.8 GB spare for the live projects.

**Separate 100 GB disk, with 4 GB of it as swap.** If she fills her disk, the live projects are not affected. The swap is a cushion for the VPS, not for her container. With the 47 GB boot disk, the total is about 147 GB of Oracle's 200 GB free limit.

**Standard tools only.** An earlier idea was a custom `dost` command. Dropped, because it would teach something that exists nowhere else.

**Two ways in: SSH on port 2222 and a browser editor.** SSH is how real servers are used. The browser needs no setup and is light on a 4 GB laptop. Port 22 is already the VPS's own SSH.

**SSH uses the VPS's IP address, with no DNS name.** Decided on 2026-12-25. The main domain and the project addresses hide the IP behind Cloudflare, and a name like `ssh.amanydv.in` would show it to anyone. Aman sends her the address directly. It never goes in this repo.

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

**Where the tools in her machine come from.** Docker, Node and Caddy come from their makers' own apt sources, because Ubuntu's versions are old or lack parts. `bootstrap.sh` checks the fingerprint of each signing key. Node 26 is the current long-term version, supported until April 2029. `unattended-upgrades` only covers Ubuntu's packages, so the rest need `sudo apt upgrade` now and then.

**code-server has a fixed version and checksum.** It has no apt source, so it is downloaded from GitHub and checked. It does not update itself. To update it on a machine that already has it, install the newer `.deb` by hand.

**code-server has no login of its own.** It only listens on `127.0.0.1:8080` inside the container, and Cloudflare Access is the login. So the Access rule must exist before the tunnel points at it, and port 8080 must never be published.

**The tunnel's token sits in a file, read by the tunnel's own account.** Cloudflare's `cloudflared service install TOKEN` puts the token in the service file and the process list, where every account can read it. systemd's own way of passing secrets to a service (`LoadCredential`) fails in this kind of container, so the file is readable by root and the `cloudflared` account only. Snapshots of the container include the token.

**No comments in the code.** Aman's choice on 2026-12-25. Names say what each part does, and the reasons live here. These parts look like they could be simplified, but each one is needed:

- **`main` is the last line of a script.** The scripts are sent through `bash -s`, so a command inside could otherwise read the rest of the script as its own input.
- **`</dev/null` after `incus exec` and `apt-get`.** Same reason.
- **`firewall.sh` uses `iptables-restore --noflush`.** Without it, every other rule in those tables would be deleted, including Docker's.
- **`forever-firewall.service` says `Wants=docker.service`, not `Requires`.** With `Requires`, stopping Docker would stop Incus too.
- **`bootstrap.sh` writes the SSH settings before installing the server.** That way it never runs with the defaults.
- **No dots in the username.** `sudo` skips files in `sudoers.d` that have a dot in their name.
- **`machine.sh` tests SSH first.** The server only starts when someone connects, and the later checks need it running.
- **`machine.sh` reads the full output of `sshd -T` before searching it.** Piping it straight into `grep -q` fails at random.
- **`isolation.sh` first checks that a port is open from the VPS.** A closed port looks the same as a blocked one.

**The GitHub repo is public.** Aman's choice on 2026-12-25. It was renamed from `forever` to `forever-cloud`. Anyone can read the firewall rules, the login setup and the open problems in the notes, so passwords, keys, tokens and the VPS IP address stay out, as before.

**One guide instead of example projects.** Aman's choice on 2026-12-25. `docs/containers.md` shows how to run Redis, Postgres and MongoDB with plain `docker run`, and what each link looks like. The Postgres, Redis and todo examples are removed, and stay in the git history.

**Aman makes her SSH key and sends it to her.** Aman's choice on 2026-12-25, because making a key herself would be too much at the start. She connects with the full command, `ssh -p 2222 -i ~/private-key USERNAME@SERVER_ADDRESS`, not with a short name from an SSH config. The usual way is that a private key never leaves the laptop it was made on. To limit the risk, the key is only for her machine, has a passphrase that is sent another way, and can be stopped by deleting one line from `authorized_keys`.
