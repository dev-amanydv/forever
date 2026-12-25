#!/usr/bin/env bash
set -euo pipefail
export INCUS_PROJECT=default
failed=0

stop() {
    echo "STOP: $1" >&2
    exit 1
}

check_setting() {
    local key=$1 expected=$2 actual
    actual=$(incus config get forever "$key")
    if [[ $actual == $expected ]]; then
        echo "PASS  $key is $actual"
    else
        echo "FAIL  $key is $actual, expected $expected"
        failed=1
    fi
}

check_in_container() {
    local name=$1
    shift
    if incus exec forever -- sh -c "$@" </dev/null >/dev/null; then
        echo "PASS  $name"
    else
        echo "FAIL  $name"
        failed=1
    fi
}

check_limit() {
    local file=$1 expected=$2
    check_in_container "$file is $expected" "test \"\$(cat /sys/fs/cgroup/$file)\" = $expected"
}

main() {
    case "$(hostname -s)" in
        practice | lima-practice) ;;
        *) stop "Expected the practice VM" ;;
    esac
    [[ $EUID == 0 ]] || stop "Run as root"
    [[ $(incus remote get-default) == local ]] || stop "Expected local Incus"

    check_setting user.forever 'forever-practice-*'
    check_setting security.privileged false
    check_setting boot.autostart true
    check_setting snapshots.expiry 7d

    check_limit memory.max 1073741824
    check_limit memory.swap.max 0
    check_limit pids.max 2048

    check_in_container "has its address" 'ip -4 -o addr show dev eth0 | grep -F " 10.77.0.10/24 "'
    check_in_container "can look up names" 'getent hosts archive.ubuntu.com'
    check_in_container "Docker is installed" 'command -v docker'
    check_in_container "Docker can run a container" 'docker -H unix:///var/run/docker.sock run --rm hello-world'

    if [[ $failed == 0 ]]; then
        echo "All practice checks passed."
    else
        echo "PROBLEM: see FAIL above."
    fi
    exit "$failed"
}

main
