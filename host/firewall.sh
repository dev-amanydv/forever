#!/usr/bin/env bash
# Firewall rules for the forever container. Safe to run again. host/undo.sh removes them.
# A restart of the machine clears the rules. forever-firewall.service applies them at boot.
set -Eeuo pipefail

bridge=foreverbr0
gateway=10.77.0.1
container_ip=10.77.0.10
ssh_port=2222
backup=/root/iptables.before-forever

stop() { echo "STOP: $1" >&2; exit 1; }

# Insert a rule at the top of a chain, unless it is already there.
connect() {
    local table=$1 chain=$2
    shift 2
    iptables -w -t "$table" -C "$chain" "$@" 2>/dev/null ||
        iptables -w -t "$table" -I "$chain" 1 "$@"
}

trap 'echo "FAILED at line $LINENO. Run host/undo.sh to remove the rules." >&2' ERR

[[ $EUID == 0 ]] || stop "Run as root"
for tool in iptables iptables-save iptables-restore; do
    command -v "$tool" >/dev/null || stop "Missing $tool"
done

# Docker checks DOCKER-USER before its own rules and never edits what is in it.
iptables -w -C FORWARD -j DOCKER-USER 2>/dev/null ||
    stop "Docker's DOCKER-USER chain is not in use. Is Docker running?"

rules=$(iptables-save) || stop "Could not read the current rules"
if [[ $rules != *FOREVER-* ]]; then
    (umask 077; printf '%s\n' "$rules" > "$backup")
    echo "Saved the current rules to $backup"
fi

# --noflush leaves every other chain alone. Each table is replaced in one step,
# so our chains are never half-written.
iptables-restore -w --noflush <<RULES
*filter
:FOREVER-INPUT - [0:0]
:FOREVER-OUT - [0:0]
:FOREVER-IN - [0:0]

# 1. Container to this machine: replies, an address, DNS. Nothing else.
-A FOREVER-INPUT -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
-A FOREVER-INPUT -p udp --dport 67 -j ACCEPT
-A FOREVER-INPUT -d $gateway -p udp --dport 53 -j ACCEPT
-A FOREVER-INPUT -d $gateway -p tcp --dport 53 -j ACCEPT
-A FOREVER-INPUT -j REJECT

# 2. Container to elsewhere: the internet, but no private networks.
#    169.254.0.0/16 includes the cloud metadata service.
-A FOREVER-OUT -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
-A FOREVER-OUT -d 10.0.0.0/8 -j REJECT
-A FOREVER-OUT -d 172.16.0.0/12 -j REJECT
-A FOREVER-OUT -d 192.168.0.0/16 -j REJECT
-A FOREVER-OUT -d 169.254.0.0/16 -j REJECT
-A FOREVER-OUT -d 100.64.0.0/10 -j REJECT
-A FOREVER-OUT -j ACCEPT

# 3. Elsewhere to the container: replies, and SSH that came in on port $ssh_port.
-A FOREVER-IN -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
-A FOREVER-IN -d $container_ip -p tcp --dport 22 -m conntrack --ctstate DNAT --ctorigdstport $ssh_port -j ACCEPT
-A FOREVER-IN -j DROP
COMMIT
*nat
:FOREVER-SSH - [0:0]
-A FOREVER-SSH -p tcp --dport $ssh_port -j DNAT --to-destination $container_ip:22
COMMIT
RULES

# Connect our chains. Blocks are in place before any port is forwarded.
connect filter DOCKER-USER -o "$bridge" -j FOREVER-IN
connect filter DOCKER-USER -i "$bridge" -j FOREVER-OUT
connect filter INPUT -i "$bridge" -j FOREVER-INPUT
connect nat PREROUTING ! -i "$bridge" -m addrtype --dst-type LOCAL -j FOREVER-SSH

echo "Firewall rules for $bridge are in place."
