#!/usr/bin/env bash
# Run inside the practice VM, after host/firewall.sh. It copies the VPS's reject
# rules, starts a stand-in project and an outside computer, checks what can reach
# what, then removes all of that again. Pass "without" to show what fails when
# host/firewall.sh has not run.
set -euo pipefail

mode=${1:-with}
gateway=10.77.0.1
container_ip=10.77.0.10
outside_ip=198.51.100.1
project_ip=172.30.0.10
failures=0

case "$(hostname -s)" in practice|lima-practice) ;; *) echo "Expected practice VM" >&2; exit 1;; esac
[[ $EUID == 0 ]] || { echo "Run as root" >&2; exit 1; }

reject=(-j REJECT --reject-with icmp-host-prohibited)
cleanup() {
    set +e
    iptables -w -D INPUT -m comment --comment fw-test "${reject[@]}"
    iptables -w -D INPUT -m comment --comment fw-test -p tcp --dport 22 -j ACCEPT
    iptables -w -D INPUT -m comment --comment fw-test -i lo -j ACCEPT
    iptables -w -D INPUT -m comment --comment fw-test -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
    iptables -w -D FORWARD -m comment --comment fw-test "${reject[@]}"
    docker rm -f fw-test-project
    docker network rm fw-test
    ip netns del fw-test
    ip link del fw-test0
    incus exec forever -- systemctl stop fw-test </dev/null
} >/dev/null 2>&1
trap cleanup EXIT
cleanup
set -e

# The VPS's own rules, in the same order.
iptables -w -A INPUT -m comment --comment fw-test -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
iptables -w -A INPUT -m comment --comment fw-test -i lo -j ACCEPT
iptables -w -A INPUT -m comment --comment fw-test -p tcp --dport 22 -j ACCEPT
iptables -w -A INPUT -m comment --comment fw-test "${reject[@]}"
iptables -w -A FORWARD -m comment --comment fw-test "${reject[@]}"

# A stand-in project, published on port 8099.
docker network create --subnet 172.30.0.0/24 fw-test >/dev/null
docker run -d --name fw-test-project --network fw-test --ip "$project_ip" -p 8099:80 \
    busybox httpd -f >/dev/null

# A stand-in for a computer on the internet.
ip netns add fw-test
ip link add fw-test0 type veth peer name eth0 netns fw-test
ip addr add "$outside_ip/24" dev fw-test0
ip link set fw-test0 up
ip -n fw-test addr add 198.51.100.2/24 dev eth0
ip -n fw-test link set eth0 up
ip -n fw-test route add default via "$outside_ip"

# Restart the container, so it has to ask for its address again.
incus restart forever </dev/null
address=missing
for _ in {1..20}; do
    if incus exec forever -- ip -4 -o addr show dev eth0 </dev/null 2>/dev/null | grep -Fq " $container_ip/24 "; then
        address=yes
        break
    fi
    sleep 1
done
# Something that answers on the container's port 22. It has no SSH server yet.
incus exec forever -- systemd-run --quiet --unit=fw-test python3 -m http.server 22 </dev/null
sleep 2

report() {
    local name=$1 expected=$2 actual=$3
    if [[ $actual == "$expected" ]]; then
        printf 'PASS  %-48s %s\n' "$name" "$actual"
    else
        printf 'FAIL  %-48s %s, expected %s\n' "$name" "$actual" "$expected"
        failures=$((failures + 1))
    fi
}
# Try to open a TCP connection, from the container or from outside.
try='timeout 4 bash -c "</dev/tcp/$1/$2" 2>/dev/null && echo open || echo blocked'
inside() { incus exec forever -- sh -c "$try" sh "$1" "$2" </dev/null; }
outside() { ip netns exec fw-test sh -c "$try" sh "$1" "$2" </dev/null; }

report "container gets its address" yes "$address"
report "container uses DNS" yes "$(incus exec forever -- sh -c 'getent hosts archive.ubuntu.com >/dev/null && echo yes || echo no' </dev/null)"
report "container to the internet" open "$(inside 1.1.1.1 443)"
report "container to this machine's SSH" blocked "$(inside "$gateway" 22)"
report "container to this machine's SSH, other address" blocked "$(inside "$outside_ip" 22)"
report "container to a project's address" blocked "$(inside "$project_ip" 80)"
report "container to a project's published port" blocked "$(inside "$gateway" 8099)"
report "container to the metadata service" blocked "$(inside 169.254.169.254 80)"
report "outside to the container, port 2222" open "$(outside "$outside_ip" 2222)"
report "outside to the container directly" blocked "$(outside "$container_ip" 22)"
report "outside to a project" open "$(outside "$outside_ip" 8099)"
report "outside to this machine's SSH" open "$(outside "$outside_ip" 22)"

if (( failures > 0 )); then
    echo "$failures checks failed."
    [[ $mode == without ]] || exit 1
else
    echo "All firewall checks passed."
fi
