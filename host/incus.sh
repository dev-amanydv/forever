#!/usr/bin/env bash
set -Eeuo pipefail
export LC_ALL=C
export INCUS_PROJECT=default

container=forever
pool=forever-pool
image=images:ubuntu/24.04
network=foreverbr0
folder=/mnt/forever
source="$folder/incus"
marker="$folder/.forever-subvolume"
gateway=10.77.0.1/24
container_ip=10.77.0.10
snapshot_pattern="nightly-{{ creation_date|date:'2006-01-02_15-04' }}"

log() { printf '[%s] %s\n' "$(date -u +%FT%TZ)" "$*" >&2; }
stop() { log "STOP: $*"; exit 1; }

configure_environment() {
    environment=${1:-}
    case "$environment" in
        practice) memory_limit=1GiB ;;
        production) memory_limit=6GiB ;;
        *) stop "Usage: incus.sh practice | production EXPECTED_HOSTNAME" ;;
    esac
    if [[ $environment == production ]]; then
        [[ -n ${2:-} && $(hostname) == "$2" ]] || stop "Production hostname mismatch"
    else
        case "$(hostname -s)" in
            practice|lima-practice) ;;
            *) stop "Expected the practice Lima VM" ;;
        esac
    fi
    case "$(date +%z)" in
        +0000) schedule="30 20 * * *" ;;
        +0530) schedule="0 2 * * *" ;;
        *) stop "Check the host scheduler timezone before choosing a 02:00 IST schedule" ;;
    esac
}

validate_host() {
    [[ $EUID == 0 ]] || stop "Run as root"
    local cmd
    for cmd in incus btrfs ip findmnt flock python3 awk timeout; do
        command -v "$cmd" >/dev/null || stop "Missing $cmd"
    done
    exec 9>/run/forever-provision.lock
    flock -n 9 || stop "Another provisioning run holds the lock"
    [[ $(incus remote get-default) == local ]] || stop "Expected local Incus"
}

validate_mount() {
    local expected
    expected=$(findmnt --fstab -nro SOURCE --mountpoint "$folder") || stop "Missing fstab entry"
    [[ $expected =~ ^UUID=[0-9a-fA-F-]{36}$ ]] || stop "Expected one UUID in fstab"
    [[ ! -L $folder && $(findmnt -nro FSTYPE --mountpoint "$folder") == btrfs &&
       $(findmnt -nro LABEL --mountpoint "$folder") == forever-data &&
       $(findmnt -nro UUID --mountpoint "$folder") == "${expected#UUID=}" ]] ||
        stop "Wrong or missing forever-data mount"
    owner="forever-$environment-${expected#UUID=}"
}

subvolume_id() {
    btrfs subvolume show "$source" | awk '$1 == "UUID:" {print $2}'
}

check_source() {
    [[ ! -L $source && ! -L $marker ]] || stop "Refusing symlinks in storage paths"
    if [[ -e $source || -e $marker ]]; then
        local id
        [[ -d $source && -f $marker ]] || stop "Unmarked or incomplete storage. Inspect before reuse."
        id=$(subvolume_id) || stop "Cannot inspect subvolume"
        [[ -n $id && $(cat "$marker") == "$owner $id" ]] || stop "Storage ownership mismatch"
    fi
}

# Read complete inventories. A failed lookup must never be treated as absence.
# Python's JSON and ipaddress libraries avoid parsing tables or guessing CIDR overlaps.
inspect_state() {
    local state
    state=$(python3 - "$pool" "$source" "$network" "$gateway" "$container" "$container_ip" "$owner" <<'PY'
import ipaddress, json, subprocess, sys
pool, source, bridge, gateway, name, address, owner = sys.argv[1:]
def read(*args):
    result = json.loads(subprocess.check_output(args))
    if not isinstance(result, list):
        sys.exit("Invalid inventory from " + args[0])
    return result

def lookup(key, *args):
    rows = [r for r in read("incus", *args, "--format", "json") if r["name"] == key]
    if len(rows) > 1:
        sys.exit("Ambiguous resource " + key)
    return rows[0] if rows else None

def require(ok, message):
    if not ok:
        sys.exit(message)

p = lookup(pool, "storage", "list")
n = lookup(bridge, "network", "list")
c = lookup(name, "list")
if p:
    require(p["driver"] == "btrfs" and p["config"].get("source") == source,
            "Conflicting pool driver or source")
if n:
    require(n["managed"] and n["type"] == "bridge", "Unmanaged or conflicting bridge")
    for key, expected in {"user.forever": owner, "ipv4.address": gateway,
                          "ipv4.nat": "true", "ipv6.address": "none"}.items():
        require(n["config"].get(key) == expected, "Unexpected bridge option " + key)
    require(n["config"].get("ipv4.dhcp", "true") != "false", "DHCP disabled")
links = read("ip", "-j", "link", "show")
require(not any(l["ifname"] == bridge for l in links) or n, "Interface name in use")
subnet = ipaddress.ip_interface(gateway).network
for route in read("ip", "-j", "-4", "route", "show", "table", "all"):
    dst = route.get("dst", "default")
    if dst in ("default", "0.0.0.0/0") or (n and route.get("dev") == bridge):
        continue
    require(not subnet.overlaps(ipaddress.ip_network(dst, strict=False)), "Route overlaps " + dst)

status, nic = "missing", "no"
if c:
    require(p and n, "Existing instance missing its storage or bridge")
    require(c["type"] == "container" and not c["profiles"], "Unexpected type or profiles")
    cfg = c["config"]
    require(cfg.get("user.forever") == owner and cfg.get("security.privileged") == "false",
            "Unmarked or privileged instance")
    status = c["status"].lower()
    require(status in ("running", "stopped"), "Unexpected state " + status)
    devices = c["devices"]
    require(set(devices) <= {"root", "eth0"}, "Unexpected additional device")
    root = devices.get("root", {})
    require((root.get("type"), root.get("pool"), root.get("path")) == ("disk", pool, "/"),
            "Wrong root device")
    if "eth0" in devices:
        d = devices["eth0"]
        require((d.get("type"), d.get("network"), d.get("name"), d.get("ipv4.address"))
                == ("nic", bridge, "eth0", address), "Unexpected eth0")
        nic = "yes"
    require(status != "running" or nic == "yes", "Running instance missing eth0")
print("yes" if p else "no", "yes" if n else "no", status, nic)
PY
    ) || stop "Inventory check failed. Review the error above."
    read -r have_pool have_network status have_nic <<< "$state"
    if [[ $have_pool == yes && ! -d $source ]]; then
        stop "Pool exists without its verified subvolume"
    fi
}

ensure_storage() {
    if [[ ! -e $source ]]; then
        btrfs subvolume create "$source"
        local id
        id=$(subvolume_id)
        [[ -n $id ]] || stop "Missing Btrfs subvolume UUID"
        (set -C; printf '%s %s\n' "$owner" "$id" > "$marker")
    fi
    check_source
    if [[ $have_pool == no ]]; then
        incus storage create "$pool" btrfs source="$source"
    fi
}

ensure_network() {
    if [[ $have_network == no ]]; then
        incus network create "$network" ipv4.address="$gateway" ipv4.nat=true \
            ipv6.address=none user.forever="$owner"
    fi
}

ensure_container() {
    if [[ $status == missing ]]; then
        incus init "$image" "$container" --no-profiles --storage "$pool" \
            -c security.privileged=false -c user.forever="$owner" -c boot.autostart=false
    fi
    if [[ $have_nic == no ]]; then
        incus config device add "$container" eth0 nic network="$network" \
            name=eth0 ipv4.address="$container_ip"
    fi
}

ensure_config() {
    local key=$1 expected=$2 current
    current=$(incus config get "$container" "$key") || stop "Cannot read $key"
    [[ $current != "$expected" ]] || return 0
    [[ $status == stopped ]] || stop "$key differs on a running instance. Review before changing."
    log "Configuring $key"
    incus config set "$container" "$key=$expected"
    [[ $(incus config get "$container" "$key") == "$expected" ]] || stop "Failed to verify $key"
}

configure_instance() {
    ensure_config limits.memory "$memory_limit"
    ensure_config limits.memory.enforce hard
    ensure_config limits.memory.swap false
    ensure_config limits.cpu.priority 3
    ensure_config limits.processes 2048
    ensure_config security.nesting true
    ensure_config snapshots.expiry 7d
    ensure_config snapshots.pattern "$snapshot_pattern"
    ensure_config snapshots.schedule.stopped true
    ensure_config snapshots.schedule "$schedule"
    ensure_config boot.autostart true
}

wait_for_network() {
    local attempt addresses
    for attempt in {1..30}; do
        if addresses=$(timeout 5 incus exec "$container" -- ip -4 -o addr show dev eth0) &&
           awk -v ip="$container_ip" '$3=="inet" {split($4,a,"/"); if(a[1]==ip) ok=1}
               END {exit !ok}' <<< "$addresses"; then
            return 0
        fi
        if (( attempt < 30 )); then sleep 2; fi
    done
    stop "Expected $container_ip on eth0. Inspect incus info $container"
}

main() {
    trap 'log "Failed at line $LINENO. Inspect the error and retry after correction."' ERR
    configure_environment "$@"
    validate_host
    validate_mount
    check_source
    inspect_state
    log "$environment: pool=$have_pool bridge=$have_network instance=$status"
    if [[ $status == missing ]]; then
        incus image info "$image" >/dev/null || stop "Image unavailable: $image"
    fi
    ensure_storage
    ensure_network
    inspect_state
    [[ $have_pool == yes && $have_network == yes ]] || stop "Missing pool or network"
    ensure_container
    inspect_state
    [[ $status != missing && $have_nic == yes ]] || stop "Incomplete instance"
    configure_instance
    validate_mount
    if [[ $status == stopped ]]; then incus start "$container"; fi
    wait_for_network
    inspect_state
    [[ $status == running ]] || stop "Instance is not running"
    log "$container running with $container_ip. Docker and reboot checks are separate."
}

main "$@"
