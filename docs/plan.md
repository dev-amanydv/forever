# Plan

"You" is Aman, "she" is the friend, and "VM" is the Oracle VPS unless it says practice VM.

**Goal:** she gets a full Linux dev machine with her own `sudo`, reached by direct SSH or a browser tab, with nothing to install on her 4 GB RAM Windows laptop. It must cost nothing and never endanger the three live projects.

**Keep it real:** it behaves like a normal Ubuntu machine, so everything she learns works elsewhere too.

## The idea in one picture

```
                         Her Windows laptop
              |                                  |
     1. Browser (easiest)               2. Direct SSH
     dev.amanydv.in                     ssh -p 2222 -i KEY USER@IP
              |                                  |
     Cloudflare login (email code)      SSH key only, no passwords
              |                                  |
              |  tunnel                          |  port 2222
              v                                  v
+------------------ Your Oracle VM (2 cores, 12 GB) ------------------+
|                                                                     |
|  Your projects (untouched)      "forever" container = her machine   |
|  nginx, firstreport,      X     6 GB max, own sudo, own Docker      |
|  hireflow, excali      blocked  +---------------------------------+ |
|                                 | SSH server   direct login       | |
|  Your own SSH, port 22          | code-server  VS Code in browser | |
|  Boot disk, 47 GB               | cloudflared  the tunnel's end   | |
|                                 | Caddy        publishes her apps | |
|                                 | Docker       Postgres, Redis... | |
|                                 +---------------------------------+ |
|                                  New disk, 100 GB                   |
+---------------------------------------------------------------------+
```

Both ways lead to the same user, files and running programs. She has no account on your VM itself, only inside `forever`.

## What each part does

| Part | Job | Why this one |
|---|---|---|
| **Incus** | Makes a "computer inside your computer" | Full root for her, without root on your VM. Has limits and snapshots |
| **btrfs** on the new disk | Stores the container | Snapshots are near-instant and only use space for what changed |
| **SSH on port 2222** | Direct terminal access | How real servers are used. Port 22 is already your VM's own SSH |
| **code-server** | VS Code in a browser tab | Almost no load on a 4 GB laptop, and works from a college PC |
| **Cloudflare Tunnel** | Connects your domain to the container | Needs no open web ports, and your nginx stays as it is |
| **Cloudflare Access** | The login | Email code, no password to leak |
| **Caddy** | Routes addresses to apps | A real web server with a short, readable config. Publishing an app is a real skill to learn |

## How it works in practice

**Connecting with SSH:** `ssh -p 2222 -i ~/private-key USERNAME@SERVER_ADDRESS` from Windows Terminal, with no SSH config to set up. The VM passes port 2222 straight to her container, so she never touches your VM's login. From there:
- `scp` copies files.
- `ssh -L 5432:localhost:5432 ...` lets a database app on her laptop reach her Postgres privately.
- Desktop VS Code can connect with Remote-SSH, if the laptop's memory allows.

**Opening the editor:** `dev.amanydv.in` -> Cloudflare asks for an email code -> tunnel -> code-server. The typing happens in the browser; the code, terminal and builds all run on the VM.

**Starting a database:** write a normal `compose.yml`, run `docker compose up -d`, and connect with `psql` or an app at `localhost:5432`. Same as on any machine.

**Building an app:** `git clone`, `npm install`, `npm run dev`. The editor detects the port and offers to open it. `preview.amanydv.in` also points at port 3000, for apps that need a proper address. Both need login.

**Putting it online:** add three lines to `/etc/caddy/Caddyfile` and run `sudo systemctl reload caddy`, just like on a real server:

```
http://todo.amanydv.in {
    reverse_proxy localhost:3000
}
```

**Installing something new:** `sudo apt install ...`. It is her machine, with real root.

**Breaking everything:** you restore last night's snapshot. Your projects never notice.

### Addresses

| Address | Shows | Who can open it |
|---|---|---|
| `forever.amanydv.in` | Welcome page and your note | Login only |
| `dev.amanydv.in` | Editor and terminal | Login only |
| The VM's IP address, port 2222 | Direct SSH | Only registered SSH keys |
| `preview.amanydv.in` | App being worked on | Login only |
| `todo`, `links`, `chat`, `jobs`, `play` `.amanydv.in` | Finished projects | Public, only once added to Caddy |

SSH has no name of its own: `ssh.amanydv.in` would have to be "DNS only" in Cloudflare, which shows the VM's IP address to anyone. She gets the IP from you directly, and it never goes in this repo.

The public names are connected to the tunnel upfront, so no Cloudflare API key, which could change your whole domain, is ever stored in the container. Adding another name later takes you a minute in Cloudflare.

## Other ways to do this

| Option | Good | Why not |
|---|---|---|
| New user on your VM, with sudo or Docker access | 10-minute setup | Effectively gives her root over your projects |
| New user on your VM, no sudo, rootless Docker | Simple, lighter than Incus | No `apt install`, shares ports with your projects, no whole-machine undo |
| Dev environment as a plain Docker container | You already have Docker | Docker inside it needs privileged mode, which breaks isolation |
| A second Oracle VM | Strongest isolation | Your VM already uses the full free allowance (2 cores, 12 GB) |
| Her own Oracle account | Fully hers, 12 GB to herself | Needs her card and signup. **Best long-term move** |
| GitHub Codespaces | Nothing to run | Monthly limit and sleeps when idle. **Good backup option** |
| Coder, Gitpod-style platforms | Polished | Built for teams, too heavy for one person |
| SSH through Cloudflare Tunnel | No open port | She must install `cloudflared` on her laptop. Direct SSH is simpler and more real |

**Recommended: Incus, with direct SSH and code-server.** It is the only option here that gives her real root and protects your projects.

## Protecting your projects

| Risk | Protection |
|---|---|
| Uses all the RAM | Hard 6 GB limit; her processes are killed first. 4 GB swap kept for your side only |
| Uses all the CPU | Her container gets lower priority when both are busy |
| Fills the disk | Separate disk, so your boot disk cannot fill up |
| Reaches your databases | Firewall blocks all private networks, the VM itself, and Oracle's metadata service |
| A firewall change breaks Docker | Rules live in their own chains, are saved first, and have a tested undo script |
| Bots attack port 2222 | SSH keys only; passwords and root login off. The port opens only after that is tested |
| Browser login misconfigured, exposing a root terminal | Login is created before the address goes live, and the tunnel also rejects requests without a valid login |

Honest limits:
- The container shares your VM's kernel. This is fine for someone you trust, but is not as strong as a separate VM.
- `hireflow-agent` is already using 746 MB of its own 768 MB limit. That is unrelated to this work, but worth a look.
- hireflow and excali are not backed up. Only firstreport is.

## Learning phases

Each step: learn the idea, write it, review, test in the practice VM, run on the VPS, explain it back. Run `host/health.sh` before and after every VPS change.

**Phase 0: Health check and practice VM.** *Bash, SSH, exit codes*
- `host/health.sh`, then a small Ubuntu 24.04 VM on the Mac (about 17 GB free, so keep it small).

**Phase 1: Disk and container.** *Filesystems, containers, resource limits*
- `host/disk.sh`: confirm the disk is 100 GB, unmounted and blank, then 4 GB swap and the rest btrfs. Use unique IDs, never `/dev/sdb` or Oracle's shortcut names. Mount with `nofail`.
- `host/incus.sh`: network `10.77.0.0/24`, IPv4 only, fixed address. Unprivileged Ubuntu 24.04 container with 6 GB RAM, lower CPU priority, a process limit, nesting for Docker, start on boot, nightly snapshots kept 7 days.
- **Checkpoint:** Docker must run inside it. If Ubuntu's Incus 6.0.0 clashes, stop and decide on newer packages.

**Phase 2: Isolation.** *Networking, NAT, iptables*
- `host/firewall.sh` and `host/undo.sh`: own chains via `DOCKER-USER` and the input chain, port 2222 forwarded to the container, re-applied by a systemd service. Save current rules first. Never overwrite `/etc/iptables`.

**Phase 3: Her machine.** *Linux admin, systemd, SSH security*
- `container/bootstrap.sh`: her user, Docker, Git, Node LTS, Python, code-server, Caddy. SSH with keys only, no root login. Then a `clean-install` snapshot.

**Phase 4: Access.** *DNS, HTTPS, reverse proxies*
- Open TCP 2222 in Oracle's security list, only after key-only login is tested. No DNS name for SSH.
- Cloudflare Zero Trust (Free plan; it may ask for a card), tunnel, and a login rule for your email. The tunnel token goes straight into the container, never in chat or git.

**Phase 5: Handover.** *Docker Compose, full stack*
- `docs/containers.md`: a guide to creating containers, using them in the web IDE, and using them from her own laptop over SSH. Then `welcome/` with your note.
- Rehearse on a slow laptop, then take a `handover` snapshot.
- At handover: add her email and start in the browser. Send her a ready-made SSH key and her connect command, and remove your temporary key. Tell her VPS admins can technically see her files, and check who still needs the `opc` and `dheeraj` accounts.

## Looking after it

- **Code:** push to GitHub from day one. Snapshots sit on the same disk, so they are an undo button, not a backup.
- **Disk backup:** Oracle includes five free volume backups. Take one before handover, then monthly.
- **Idle VMs:** Oracle may reclaim free VMs with low CPU, network and memory use. Hers should raise usage, but that is not guaranteed.
- **Reboot:** your VM has one pending. Do it separately, at a time you choose. It is also the real test that everything restarts by itself.

## How we will know it works

| Check | Expected |
|---|---|
| Your containers and three public APIs, before and after each phase | Same health and same responses |
| From `forever`: reach your containers, the VM's SSH, `169.254.169.254` | All blocked |
| From `forever`: reach the internet, DNS, pull a Docker image | All work |
| Use more than 6 GB inside `forever` | Killed inside, your projects unaffected |
| Restart the container, re-run the firewall service | Everything returns by itself |
| Restore a snapshot after deleting files | Files are back |
| SSH from your Mac on port 2222 | Key works; password, root and unknown keys are refused |
| Scan the VM from your Mac | 2222 is the only newly open port |
| Open `dev.amanydv.in` in a private window | Login page, never the editor |
| Start a container from the guide, connect with its link, preview an app, publish it with Caddy, take it down | Works from both the browser and SSH, using only standard commands |
| Run `undo.sh` on the firewall, then re-apply | Rules match the saved copy, then return |
