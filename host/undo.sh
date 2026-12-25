#!/usr/bin/env bash
set -Eeuo pipefail

bridge=foreverbr0

stop() {
    echo "STOP: $1" >&2
    exit 1
}

delete_rule() {
    local table=$1 chain=$2
    shift 2
    while iptables -w -t "$table" -C "$chain" "$@" 2>/dev/null; do
        iptables -w -t "$table" -D "$chain" "$@"
    done
}

delete_chain() {
    local table=$1 chain=$2
    if iptables -w -t "$table" -S "$chain" >/dev/null 2>&1; then
        iptables -w -t "$table" -F "$chain"
        iptables -w -t "$table" -X "$chain"
    fi
}

disconnect_chains() {
    delete_rule nat PREROUTING ! -i "$bridge" -m addrtype --dst-type LOCAL -j FOREVER-SSH
    delete_rule filter INPUT -i "$bridge" -j FOREVER-INPUT
    delete_rule filter DOCKER-USER -i "$bridge" -j FOREVER-OUT
    delete_rule filter DOCKER-USER -o "$bridge" -j FOREVER-IN
}

delete_chains() {
    delete_chain nat FOREVER-SSH
    delete_chain filter FOREVER-INPUT
    delete_chain filter FOREVER-OUT
    delete_chain filter FOREVER-IN
}

check_nothing_left() {
    local rules
    rules=$(iptables-save) || stop "Could not read the rules"
    [[ $rules != *FOREVER-* ]] || stop "Some FOREVER rules are still there. Check iptables-save."
}

main() {
    trap 'echo "FAILED at line $LINENO. Check iptables-save for FOREVER." >&2' ERR
    [[ $EUID == 0 ]] || stop "Run as root"
    disconnect_chains
    delete_chains
    check_nothing_left
    echo "Firewall rules for $bridge are removed."

    if systemctl is-enabled --quiet forever-firewall.service 2>/dev/null; then
        echo "They will return at the next boot. To stop that: systemctl disable forever-firewall.service"
    fi
}

main
