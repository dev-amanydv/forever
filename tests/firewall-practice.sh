#!/usr/bin/env bash
set -euo pipefail

mode=${1:-with}
gateway=10.77.0.1
container_ip=10.77.0.10
outside_ip=198.51.100.1
outside_computer_ip=198.51.100.2
project_ip=172.30.0.10
project_port=8099
ours=(-m comment --comment fw-test)
reject=(-j REJECT --reject-with icmp-host-prohibited)
failures=0

stop() {
    echo "STOP: $1" >&2
    exit 1
}

change_vps_rules() {
    local action=$1
    iptables -w "$action" INPUT "${ours[@]}" -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
    iptables -w "$action" INPUT "${ours[@]}" -i lo -j ACCEPT
    iptables -w "$action" INPUT "${ours[@]}" -p tcp --dport 22 -j ACCEPT
    iptables -w "$action" INPUT "${ours[@]}" "${reject[@]}"
    iptables -w "$action" FORWARD "${ours[@]}" "${reject[@]}"
}

clean_up() {
    set +e
    change_vps_rules -D
    docker rm -f fw-test-project
    docker network rm fw-test
    ip netns del fw-test
    ip link del fw-test0
    incus exec forever -- systemctl stop fw-test </dev/null
    set -e
} >/dev/null 2>&1

start_project() {
    docker network create --subnet 172.30.0.0/24 fw-test >/dev/null
    docker run -d --name fw-test-project --network fw-test --ip "$project_ip" \
        -p "$project_port:80" busybox httpd -f >/dev/null
}

start_outside_computer() {
    ip netns add fw-test
    ip link add fw-test0 type veth peer name eth0 netns fw-test
    ip addr add "$outside_ip/24" dev fw-test0
    ip link set fw-test0 up
    ip -n fw-test addr add "$outside_computer_ip/24" dev eth0
    ip -n fw-test link set eth0 up
    ip -n fw-test route add default via "$outside_ip"
}

restart_container() {
    incus restart forever </dev/null
    address=missing
    for _ in {1..20}; do
        if incus exec forever -- ip -4 -o addr show dev eth0 </dev/null 2>/dev/null |
            grep -F " $container_ip/24 " >/dev/null; then
            address=yes
            break
        fi
        sleep 1
    done
}

answer_on_ssh_port() {
    incus exec forever -- systemd-run --quiet --unit=fw-test python3 -m http.server 22 </dev/null
    sleep 2
}

report() {
    local name=$1 expected=$2 actual=$3
    if [[ $actual == "$expected" ]]; then
        printf 'PASS  %-48s %s\n' "$name" "$actual"
    else
        printf 'FAIL  %-48s %s, expected %s\n' "$name" "$actual" "$expected"
        failures=$((failures + 1))
    fi
}

connect='timeout 4 bash -c "</dev/tcp/$1/$2" 2>/dev/null && echo open || echo blocked'

from_container() {
    incus exec forever -- sh -c "$connect" sh "$1" "$2" </dev/null
}

from_outside() {
    ip netns exec fw-test sh -c "$connect" sh "$1" "$2" </dev/null
}

container_uses_dns() {
    incus exec forever -- sh -c 'getent hosts archive.ubuntu.com >/dev/null && echo yes || echo no' </dev/null
}

run_checks() {
    report "container gets its address" yes "$address"
    report "container uses DNS" yes "$(container_uses_dns)"
    report "container to the internet" open "$(from_container 1.1.1.1 443)"
    report "container to this machine's SSH" blocked "$(from_container "$gateway" 22)"
    report "container to this machine's SSH, other address" blocked "$(from_container "$outside_ip" 22)"
    report "container to a project's address" blocked "$(from_container "$project_ip" 80)"
    report "container to a project's published port" blocked "$(from_container "$gateway" "$project_port")"
    report "container to the metadata service" blocked "$(from_container 169.254.169.254 80)"
    report "outside to the container, port 2222" open "$(from_outside "$outside_ip" 2222)"
    report "outside to the container directly" blocked "$(from_outside "$container_ip" 22)"
    report "outside to a project" open "$(from_outside "$outside_ip" "$project_port")"
    report "outside to this machine's SSH" open "$(from_outside "$outside_ip" 22)"
}

main() {
    case "$(hostname -s)" in
        practice | lima-practice) ;;
        *) stop "Expected the practice VM" ;;
    esac
    [[ $EUID == 0 ]] || stop "Run as root"

    trap clean_up EXIT
    clean_up
    change_vps_rules -A
    start_project
    start_outside_computer
    restart_container
    answer_on_ssh_port
    run_checks

    if (( failures == 0 )); then
        echo "All firewall checks passed."
    else
        echo "$failures checks failed."
        [[ $mode == without ]] || exit 1
    fi
}

main
