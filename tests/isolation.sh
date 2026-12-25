#!/usr/bin/env bash
# Check that the forever container can reach the internet, but not this machine
# or its projects. Only opens connections: changes nothing, safe on the VPS.
set -uo pipefail
export INCUS_PROJECT=default
failed=0

# Try to connect to ADDRESS PORT, from this machine or from the container.
from_here() { timeout 3 bash -c "</dev/tcp/$1/$2" 2>/dev/null; }
from_container() {
    timeout 15 incus exec forever -- timeout 4 bash -c "</dev/tcp/$1/$2" </dev/null 2>/dev/null
}

result() {
    printf '%-5s %s\n' "$1" "$2"
    [[ $1 != FAIL ]] || failed=1
}

must_reach() {
    if from_container "$2" "$3"; then result PASS "can reach $1"; else result FAIL "cannot reach $1"; fi
}

# A closed port looks the same as a blocked one, so first check that it is open from here.
must_not_reach() {
    if ! from_here "$2" "$3"; then
        result SKIP "nothing answers at $1"
    elif from_container "$2" "$3"; then
        result FAIL "can reach $1"
    else
        result PASS "blocked from $1"
    fi
}

[[ $EUID == 0 ]] || { echo "Run as root" >&2; exit 1; }
incus exec forever -- true </dev/null || { echo "Cannot run commands in the container" >&2; exit 1; }

if incus exec forever -- getent hosts github.com </dev/null >/dev/null; then
    result PASS "can look up names"
else
    result FAIL "cannot look up names"
fi
must_reach "the internet" 1.1.1.1 443

if [[ -z $(incus exec forever -- ip -6 addr show scope global </dev/null) ]]; then
    result PASS "has no public IPv6 address"
else
    result FAIL "has an IPv6 address, and the rules only cover IPv4"
fi

addresses=$(ip -4 -o addr show scope global | awk '{split($4, a, "/"); print $2, a[1]}')
while read -r interface address; do
    must_not_reach "this machine's SSH through $interface" "$address" 22
done <<< "$addresses"

must_not_reach "the cloud metadata service" 169.254.169.254 80

# Every running project, at each of its own addresses and ports.
projects=$(docker ps -q | xargs -r docker inspect -f \
    '{{$n := .Name}}{{$p := .NetworkSettings.Ports}}{{range .NetworkSettings.Networks}}{{$ip := .IPAddress}}{{range $port, $x := $p}}{{$n}} {{$ip}} {{$port}}{{"\n"}}{{end}}{{end}}')
while read -r name address port; do
    [[ $port == */tcp && -n $address ]] || continue
    must_not_reach "${name#/} port ${port%/tcp}" "$address" "${port%/tcp}"
done <<< "$projects"

# The ports that projects publish on this machine, at its main address.
main_address=$(ip -4 route get 1.1.1.1 | awk '{for (i = 1; i < NF; i++) if ($i == "src") print $(i + 1)}')
published=$(docker ps -q | xargs -r docker inspect -f \
    '{{$n := .Name}}{{range $port, $x := .NetworkSettings.Ports}}{{range $x}}{{$n}} {{.HostIp}} {{.HostPort}} {{$port}}{{"\n"}}{{end}}{{end}}')
while read -r name listen port kind; do
    [[ $kind == */tcp && $listen == 0.0.0.0 ]] || continue
    must_not_reach "${name#/} published port $port" "$main_address" "$port"
done <<< "$published"

if [[ $failed == 0 ]]; then echo "All isolation checks passed."; else echo "ISOLATION PROBLEM: see FAIL above."; fi
exit "$failed"
