#!/usr/bin/env bash
set -uo pipefail
username=${1:?Usage: machine.sh USERNAME}
token=/etc/cloudflared/token
failed=0
exec 3>&1

check() {
    local name=$1
    shift
    if "$@" </dev/null >/dev/null 2>&1; then
        echo "PASS  $name"
    else
        echo "FAIL  $name"
        failed=1
    fi
}

not() {
    ! "$@"
}

as_user() {
    su - "$username" -c "$1"
}

ssh_answers() {
    timeout 5 bash -c 'exec 9<>/dev/tcp/127.0.0.1/22; read -r line <&9; [[ $line == SSH-2.0* ]]'
}

ssh_setting() {
    local settings
    settings=$(sshd -T -C "user=$username,host=x,addr=192.0.2.1") && grep -qix "$1" <<< "$settings"
}

only_ssh_and_caddy_are_open() {
    local open
    open=$(ss -Hltn | awk '{print $4}' | grep -vE '^(127\.|\[::1\]|\[::ffff:127\.)' | grep -oE '[0-9]+$' | sort -un | tr '\n' ' ')
    echo "      Open to the network: $open" >&3
    [[ $open == "22 80 " ]]
}

can_make_python_environment() {
    as_user 'd=$(mktemp -d) && python3 -m venv "$d/v" && "$d/v/bin/pip" --version; r=$?; rm -rf "$d"; exit $r'
}

check_account() {
    check "account has UID 1000"                       test "$(id -u "$username")" = 1000
    check "account has no password"                    grep -qE "^$username:[!*]" /etc/shadow
    check "sudo works without a password"              as_user 'test "$(sudo -n whoami)" = root'
    check "the image's ubuntu account is gone"         not id ubuntu
}

check_ssh() {
    check "SSH answers"                                ssh_answers
    check "SSH settings are valid"                     sshd -t
    check "SSH refuses passwords"                      ssh_setting "passwordauthentication no"
    check "SSH refuses typed answers"                  ssh_setting "kbdinteractiveauthentication no"
    check "SSH refuses root"                           ssh_setting "permitrootlogin no"
    check "SSH only allows this account"               ssh_setting "allowusers $username"
}

check_tools() {
    local tool
    for tool in git gcc make curl jq rg tmux psql python3 pip3 pipx node npm; do
        check "$tool is there"                         as_user "command -v $tool"
    done
    check "Node runs"                                  as_user 'node -e "process.exit(0)"'
    check "Python can make a virtual environment"      can_make_python_environment
    check "Docker runs without sudo"                   as_user 'docker run --rm hello-world'
    check "docker compose is there"                    as_user 'docker compose version'
}

check_web() {
    check "code-server answers"                        curl -fsSL --max-time 10 http://127.0.0.1:8080/
    check "code-server runs as this account"           pgrep -u "$username" -f code-server
    check "Caddy answers"                              curl -fsS --max-time 10 http://127.0.0.1/
    check "only SSH and Caddy are open to the network" only_ssh_and_caddy_are_open
}

check_tunnel() {
    check "the tunnel's token is not for others"       test "$(stat -c '%a %U %G' "$token")" = "640 root cloudflared"
    if [[ -s $token ]]; then
        check "the tunnel is connected"                curl -fsS --max-time 10 http://127.0.0.1:20241/ready
        check "the tunnel does not run as root"        not pgrep -u root -x cloudflared
    else
        echo "SKIP  the tunnel has no token yet"
        check "the tunnel is off without a token"      not systemctl is-active cloudflared
    fi
}

check_services() {
    local service
    for service in docker caddy "code-server@$username" ssh.socket cloudflared; do
        check "$service starts at boot"                systemctl is-enabled "$service"
    done
    check "security updates are automatic"             grep -q 'Unattended-Upgrade "1"' /etc/apt/apt.conf.d/20auto-upgrades
    check "no failed services"                         test -z "$(systemctl --failed --no-legend)"
}

main() {
    check_account
    check_ssh
    check_tools
    check_web
    check_tunnel
    check_services

    if [[ $failed == 0 ]]; then
        echo "All machine checks passed."
    else
        echo "PROBLEM: see FAIL above."
    fi
    exit "$failed"
}

main
