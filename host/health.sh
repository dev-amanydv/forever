#!/usr/bin/env bash

memory_limit=90
disk_limit=85
data_folder=/mnt/forever
failed=0

containers=(
    firstreport-app-worker-1
    firstreport-app-api-1
    firstreport-app-postgres-1
    nginx-prod-nginx-1
    hireflow-prod-hireflow-agent-1
    hireflow-prod-hireflow-api-1
    shared-redis
    excali-prod-excali-api-1
    excali-prod-excali-ws-1
)

needs_attention() {
    echo "NEEDS ATTENTION: $1"
    failed=1
}

check_usage() {
    local name=$1 usage=$2 limit=$3
    echo "Usage: ${usage}%"
    if [[ -z $usage || $usage -ge $limit ]]; then
        needs_attention "$name is ${usage:-an unknown amount}% full"
    fi
}

disk_usage() {
    df --output=pcent "$1" | tail -1 | tr -dc '0-9'
}

check_memory() {
    echo "== Memory =="
    check_usage "Memory" "$(free | awk '/Mem:/ {printf("%.0f\n", $3/$2 * 100)}')" "$memory_limit"
}

check_main_disk() {
    echo "== Main disk =="
    check_usage "The main disk" "$(disk_usage /)" "$disk_limit"
}

check_data_disk() {
    local label options
    echo "== Data disk =="

    label=$(findmnt -no LABEL --mountpoint "$data_folder")
    if [[ $label != forever-data ]]; then
        needs_attention "forever-data is not mounted at $data_folder"
        return
    fi

    options=$(findmnt -no OPTIONS --mountpoint "$data_folder")
    if [[ ,$options, != *,rw,* ]]; then
        needs_attention "$data_folder is read-only"
    fi

    check_usage "The data disk" "$(disk_usage "$data_folder")" "$disk_limit"
}

check_swap() {
    local swap
    echo "== Swap =="
    swap=$(readlink -f /dev/disk/by-label/forever-swap)
    if [[ -n $swap ]] && swapon --show=NAME --noheadings | grep -qx "$swap"; then
        echo "Swap: on"
    else
        needs_attention "forever-swap is off"
    fi
}

check_container() {
    local name=$1 status
    status=$(docker ps --filter "name=^/${name}$" --format '{{.Status}}')
    if [[ -z $status ]]; then
        needs_attention "$name is not running"
    elif [[ $status != Up* || $status == *"(unhealthy)"* || $status == *"(health: starting)"* ]]; then
        needs_attention "$name: $status"
    else
        echo "$name: $status"
    fi
}

check_containers() {
    local name
    echo "== Containers =="
    for name in "${containers[@]}"; do
        check_container "$name"
    done
}

check_api() {
    local url=$1 expected=$2 status
    status=$(curl -s -o /dev/null --max-time 10 -w '%{http_code}' "$url")
    if [[ $status == "$expected" ]]; then
        echo "$url: $status"
    else
        needs_attention "$url: $status, expected $expected"
    fi
}

check_apis() {
    echo "== APIs =="
    check_api https://hireflow-api.amanydv.in/api/v1/health 200
    check_api https://excali-api.amanydv.in/health 200
    check_api https://firstreport-api.amanydv.in/ 404
}

check_memory
check_main_disk
check_data_disk
check_swap
check_containers
check_apis

exit "$failed"
