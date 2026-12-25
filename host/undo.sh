#!/usr/bin/env bash
# Remove everything host/firewall.sh added, and nothing else. Safe to run again.
# It deletes our own rules by name. It does not load the backup file, because
# that would also throw away any rules Docker has added since.
set -Eeuo pipefail

bridge=foreverbr0

stop() { echo "STOP: $1" >&2; exit 1; }

# Delete a rule, as many times as it appears.
disconnect() {
    local table=$1 chain=$2
    shift 2
    while iptables -w -t "$table" -C "$chain" "$@" 2>/dev/null; do
        iptables -w -t "$table" -D "$chain" "$@"
    done
}

# Delete one of our chains, if it exists.
remove() {
    local table=$1 chain=$2
    if iptables -w -t "$table" -S "$chain" >/dev/null 2>&1; then
        iptables -w -t "$table" -F "$chain"
        iptables -w -t "$table" -X "$chain"
    fi
}

trap 'echo "FAILED at line $LINENO. Check iptables-save for FOREVER." >&2' ERR

[[ $EUID == 0 ]] || stop "Run as root"

# The reverse order of firewall.sh: stop forwarding the port first.
disconnect nat PREROUTING ! -i "$bridge" -m addrtype --dst-type LOCAL -j FOREVER-SSH
disconnect filter INPUT -i "$bridge" -j FOREVER-INPUT
disconnect filter DOCKER-USER -i "$bridge" -j FOREVER-OUT
disconnect filter DOCKER-USER -o "$bridge" -j FOREVER-IN

remove nat FOREVER-SSH
remove filter FOREVER-INPUT
remove filter FOREVER-OUT
remove filter FOREVER-IN

rules=$(iptables-save) || stop "Could not read the rules"
[[ $rules != *FOREVER-* ]] || stop "Some FOREVER rules are still there. Check iptables-save."

echo "Firewall rules for $bridge are removed."
if systemctl is-enabled --quiet forever-firewall.service 2>/dev/null; then
    echo "They will return at the next boot. To stop that: systemctl disable forever-firewall.service"
fi
