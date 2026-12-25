#!/usr/bin/env bash
set -uo pipefail
export INCUS_PROJECT=default
failed=0

stop() {
    echo "STOP: $1" >&2
    exit 1
}

in_container() {
    incus exec forever -- "$@" </dev/null 2>/dev/null
}

opens_from_here() {
    timeout 3 bash -c "</dev/tcp/$1/$2" 2>/dev/null
}

opens_from_container() {
    timeout 15 incus exec forever -- timeout 4 bash -c "</dev/tcp/$1/$2" </dev/null 2>/dev/null
}

leaves_container() {
    [[ $(in_container ip -4 route get "$1") == *" dev eth0 "* ]]
}

result() {
    printf '%-5s %s\n' "$1" "$2"
    [[ $1 != FAIL ]] || failed=1
}

must_reach() {
    local name=$1 address=$2 port=$3
    if opens_from_container "$address" "$port"; then
        result PASS "can reach $name"
    else
        result FAIL "cannot reach $name"
    fi
}

must_not_reach() {
    local name=$1 address=$2 port=$3
    if ! leaves_container "$address"; then
        result SKIP "the container uses the address of $name itself"
    elif ! opens_from_here "$address" "$port"; then
        result SKIP "nothing answers at $name"
    elif opens_from_container "$address" "$port"; then
        result FAIL "can reach $name"
    else
        result PASS "blocked from $name"
    fi
}

check_internet() {
    if in_container getent hosts github.com >/dev/null; then
        result PASS "can look up names"
    else
        result FAIL "cannot look up names"
    fi
    must_reach "the internet" 1.1.1.1 443
}

check_no_ipv6() {
    local addresses
    if ! addresses=$(in_container ip -6 addr show scope global); then
        result FAIL "cannot read the container's IPv6 addresses"
    elif [[ -n $addresses ]]; then
        result FAIL "has an IPv6 address, and the rules only cover IPv4"
    else
        result PASS "has no public IPv6 address"
    fi
}

check_host() {
    local interface address addresses
    addresses=$(ip -4 -o addr show scope global | awk '{split($4, a, "/"); print $2, a[1]}')
    while read -r interface address; do
        must_not_reach "this machine's SSH through $interface" "$address" 22
    done <<< "$addresses"
    must_not_reach "the cloud metadata service" 169.254.169.254 80
}

inspect_projects() {
    docker ps -q | xargs -r docker inspect -f "$1"
}

check_project_addresses() {
    local name address port projects
    projects=$(inspect_projects '{{$name := .Name}}{{$ports := .NetworkSettings.Ports}}{{range .NetworkSettings.Networks}}{{$ip := .IPAddress}}{{range $port, $_ := $ports}}{{$name}} {{$ip}} {{$port}}{{"\n"}}{{end}}{{end}}')
    while read -r name address port; do
        [[ $port == */tcp && -n $address ]] || continue
        must_not_reach "${name#/} port ${port%/tcp}" "$address" "${port%/tcp}"
    done <<< "$projects"
}

check_published_ports() {
    local name listen port kind published main_address
    main_address=$(ip -4 route get 1.1.1.1 | awk '{for (i = 1; i < NF; i++) if ($i == "src") print $(i + 1)}')
    published=$(inspect_projects '{{$name := .Name}}{{range $port, $bindings := .NetworkSettings.Ports}}{{range $bindings}}{{$name}} {{.HostIp}} {{.HostPort}} {{$port}}{{"\n"}}{{end}}{{end}}')
    while read -r name listen port kind; do
        [[ $kind == */tcp && $listen == 0.0.0.0 ]] || continue
        must_not_reach "${name#/} published port $port" "$main_address" "$port"
    done <<< "$published"
}

main() {
    [[ $EUID == 0 ]] || stop "Run as root"
    in_container true || stop "Cannot run commands in the container"

    check_internet
    check_no_ipv6
    check_host
    check_project_addresses
    check_published_ports

    if [[ $failed == 0 ]]; then
        echo "All isolation checks passed."
    else
        echo "ISOLATION PROBLEM: see FAIL above."
    fi
    exit "$failed"
}

main
