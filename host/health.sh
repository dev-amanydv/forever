#!/usr/bin/env bash
failed=0

check_memory() {
    echo "== Memory"
    usage=$(free | awk '/Mem:/ {printf("%.0f\n", $3/$2 * 100)}')
    echo "Usage: ${usage}%"

    if [[ $usage -ge 90 ]]; then
        echo "NEEDS ATTENTION"
        failed=1
    fi
}
check_disc() {
    echo "== Disc"
    usage=$(df --output=pcent / | tail -1 | tr -dc '0-9')
    echo "Usage: ${usage}%"
    if [[ $usage -ge 85 ]]; then
        echo "NEEDS ATTENTION"
        failed=1
    fi
}

check_memory
check_disc

exit "$failed"
