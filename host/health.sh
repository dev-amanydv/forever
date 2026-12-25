#!/usr/bin/env bash
failed=0

check_memory() {
    echo "== Memory =="
    usage=$(free | awk '/Mem:/ {printf("%.0f\n", $3/$2 * 100)}')
    echo "Usage: ${usage}%"

    if [[ -z $usage || $usage -ge 90 ]]; then
        echo "NEEDS ATTENTION"
        failed=1
    fi
}
check_disc() {
    echo "== Disc =="
    usage=$(df --output=pcent / | tail -1 | tr -dc '0-9')
    echo "Usage: ${usage}%"
    if [[ -z $usage || $usage -ge 85 ]]; then
        echo "NEEDS ATTENTION"
        failed=1
    fi
}

check_data_disk() {
    echo "== Data disk =="
    folder=/mnt/forever

    # Without the disk, the folder still exists on the main disk, so check what is mounted there
    label=$(findmnt -no LABEL --mountpoint "$folder")
    if [[ $label != forever-data ]]; then
        echo "NEEDS ATTENTION: forever-data is not mounted at $folder"
        failed=1
    else
        # Linux can switch a disk to read-only after errors
        options=$(findmnt -no OPTIONS --mountpoint "$folder")
        if [[ ,$options, != *,rw,* ]]; then
            echo "NEEDS ATTENTION: $folder is read-only"
            failed=1
        fi

        usage=$(df --output=pcent "$folder" | tail -1 | tr -dc '0-9')
        echo "Usage: ${usage}%"
        if [[ -z $usage || $usage -ge 85 ]]; then
            echo "NEEDS ATTENTION"
            failed=1
        fi
    fi

    swap=$(readlink -f /dev/disk/by-label/forever-swap)
    if [[ -n $swap ]] && swapon --show=NAME --noheadings | grep -qx "$swap"; then
        echo "Swap: on"
    else
        echo "NEEDS ATTENTION: forever-swap is off"
        failed=1
    fi
}

expected=(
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

check_containers() {
    echo "== CONTAINERS =="

    for container in "${expected[@]}"; do
        echo "$container"
        is_running=$(docker ps --filter "name=^/${container}$" --format '{{.Names}}')
        if [[ -n $is_running ]]; then
            echo "State: Running"
            status=$(docker ps --filter "name=^/${container}$" --format '{{.Status}}')
            if [[ $status != Up* || $status == *"(unhealthy)"* || $status == *"(health: starting)"* ]]; then
                echo "Status: unhealthy"
                failed=1
            else
                echo "Status: $status"
            fi
        else
            echo "State: Not-running"
            failed=1
        fi
    done
}

check_api() {
    local url=$1
    local expected_status=$2
    status=$(curl -s -o /dev/null --max-time 10 -w '%{http_code}' "$url")
    if [[ -z $status || $status != $expected_status ]]; then
        echo "NEEDS ATTENTION: $url: $status"
        failed=1
    else
        echo "$url : $status"
    fi
}

check_memory
check_disc
check_data_disk
check_containers
echo "== APIS =="
check_api https://hireflow-api.amanydv.in/api/v1/health 200
check_api https://excali-api.amanydv.in/health 200
check_api https://firstreport-api.amanydv.in/ 404

exit "$failed"
