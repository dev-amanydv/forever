#!/usr/bin/env bash
# Run inside the Lima VM after provisioning. No changes to host Docker.
set -euo pipefail
case "$(hostname -s)" in practice|lima-practice) ;; *) echo "Expected practice VM" >&2; exit 1;; esac
[[ $EUID == 0 && $(incus remote get-default) == local && $(incus project get-current) == default ]]
[[ $(incus config get forever user.forever) == forever-practice-* ]]
[[ $(incus config get forever security.privileged) == false ]]
[[ $(incus config get forever boot.autostart) == true ]]
[[ $(incus config get forever snapshots.expiry) == 7d ]]
incus exec forever -- sh -ec '
    ip -4 -o addr show dev eth0 | grep -F " 10.77.0.10/24 "
    getent hosts archive.ubuntu.com >/dev/null
    for item in memory.max:1073741824 memory.swap.max:0 pids.max:2048; do
        key=${item%:*}
        actual=$(cat "/sys/fs/cgroup/$key")
        echo "$key=$actual"
        [ "$actual" = "${item#*:}" ] || exit 1
    done
    command -v docker || { echo "Install Docker inside the practice container first." >&2; exit 1; }
    docker -H unix:///var/run/docker.sock run --rm hello-world
'
echo "Practice checks passed. Snapshot restore and missing-disk boot need separate rehearsals."
