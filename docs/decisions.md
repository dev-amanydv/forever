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
