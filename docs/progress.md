# Progress

Last updated: 2026-12-23

## Now

**Phase 0, step 1: Aman writes `host/health.sh`.** All four checks work and the exit codes are right, tested on the VPS with healthy and failing cases. Last fix: a failed API check prints the expected code, not the one it got.

It only reads, so it is safe to run on the VPS. It should:

- [x] Show memory and disk usage
- [x] List each expected container and its status
- [x] Print the HTTP status code of `firstreport-api`, `hireflow-api` and `excali-api` on `amanydv.in`
- [x] Exit with `0` if all is fine, or `1` if a container is unhealthy or an API doesn't respond

Look up: `free -h`, `df -h`, `docker ps --format`, `curl -s -o /dev/null -w`, bash functions, `for` loops, `$?`.

Think about: if an API returns `404` at `/`, is it down?

What the APIs return today (checked 2026-12-22, same from the Mac and the VPS):

| API | URL path | Healthy answer |
|---|---|---|
| `hireflow-api.amanydv.in` | `/api/v1/health` | `200` |
| `excali-api.amanydv.in` | `/health` | `200` |
| `firstreport-api.amanydv.in` | `/` (no health route found at the common paths) | `404`, as JSON from the app |

Containers: some have no Docker health check, so their status is only `Up ...`. The two `migrate` containers and `modest_rhodes` are stopped with exit code 0, which is normal.

Run it from the repo root. `forever-vps` is an SSH alias in `~/.ssh/config` on the Mac, so the IP address stays out of this repo:

```bash
ssh forever-vps 'bash -s' < host/health.sh
```

## Next

- Phase 0, step 2: create a small Ubuntu 24.04 practice VM on the Mac. The Mac has only about 14 GB free and 8 GB RAM.
- Then Phase 1: `host/disk.sh`

## Done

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
