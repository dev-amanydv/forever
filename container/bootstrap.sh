#!/usr/bin/env bash
set -Eeuo pipefail
export DEBIAN_FRONTEND=noninteractive

uid=1000
node_version=26

code_server_version=4.151.0
code_server_sha256=a7bfacea27dd6540399102df2f4e82197090e933081212d1187b170a809466f2

tools=(
    bash-completion build-essential ca-certificates curl dnsutils file git gnupg
    htop iputils-ping jq less lsof man-db nano netcat-openbsd postgresql-client
    ripgrep rsync tmux tree unattended-upgrades unzip vim wget zip
    python3 python3-dev python3-pip python3-venv pipx
)

log() {
    echo "[bootstrap] $1"
}

stop() {
    echo "STOP: $1" >&2
    exit 1
}

write_file() {
    local path=$1 mode=$2 new
    new=$(mktemp)
    cat > "$new"
    if cmp -s "$new" "$path"; then
        rm -f "$new"
        return 1
    fi
    install -D -m "$mode" "$new" "$path" || stop "Could not write $path"
    rm -f "$new"
    log "Wrote $path"
}

is_installed() {
    [[ $(dpkg-query -W -f='${db:Status-Status}' "$1" 2>/dev/null) == installed ]]
}

install_packages() {
    local package missing=()
    for package in "$@"; do
        is_installed "$package" || missing+=("$package")
    done
    [[ ${#missing[@]} -gt 0 ]] || return 0
    log "Installing: ${missing[*]}"
    apt-get update -q </dev/null >/dev/null
    apt-get install -y -q "${missing[@]}" </dev/null >/dev/null
}

add_source() {
    local name=$1 key_url=$2 fingerprint=$3 url=$4 suite=$5 component=$6 key_type=${7:-asc}
    local key=/etc/apt/keyrings/$name.$key_type new found
    if [[ ! -f $key ]]; then
        new=$(mktemp)
        curl -fsSL "$key_url" -o "$new" </dev/null
        found=$(gpg --show-keys --with-colons "$new" 2>/dev/null | awk -F: '$1 == "fpr" {print $10; exit}')
        [[ $found == "$fingerprint" ]] || stop "Wrong signing key for $name: $found"
        install -D -m 644 "$new" "$key"
        rm -f "$new"
    fi
    write_file "/etc/apt/sources.list.d/$name.sources" 644 <<SOURCE || true
Types: deb
URIs: $url
Suites: $suite
Components: $component
Architectures: arm64
Signed-By: $key
SOURCE
}

check_input() {
    [[ $EUID == 0 ]] || stop "Run as root"
    [[ $(systemd-detect-virt --container || true) == lxc ]] || stop "Run this inside the container"

    [[ $username =~ ^[a-z][a-z0-9_-]{0,31}$ ]] ||
        stop "Usage: bootstrap.sh USERNAME (lowercase letters, digits, - and _)"
    [[ $(dpkg --print-architecture) == arm64 ]] || stop "Expected an ARM machine"
    [[ $username != ubuntu ]] || stop "Pick another name: the ubuntu account gets removed"
}

remove_default_user() {
    if id ubuntu >/dev/null 2>&1; then
        userdel ubuntu
        rm -rf /home/ubuntu
        log "Removed the ubuntu account"
    fi
    rm -f /etc/sudoers.d/90-incus
}

create_user() {
    local owner
    if id "$username" >/dev/null 2>&1; then
        [[ $(id -u "$username") == "$uid" ]] ||
            stop "$username already exists, but is not UID $uid"
        return 0
    fi

    owner=$(getent passwd "$uid" | cut -d: -f1) || true
    [[ -z $owner ]] || stop "UID $uid already belongs to $owner"

    adduser --quiet --uid "$uid" --shell /bin/bash --disabled-password --gecos "" "$username" </dev/null
    log "Created $username"
}

allow_sudo() {
    local rule="$username ALL=(ALL) NOPASSWD:ALL"
    visudo -cqf - <<< "$rule" || stop "The sudo rule is not valid"
    write_file "/etc/sudoers.d/90-$username" 440 <<< "$rule" || true
}

setup_ssh() {
    local changed=no home=/home/$username
    write_file /etc/ssh/sshd_config.d/10-forever.conf 644 <<SSHD && changed=yes
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
AuthenticationMethods publickey
AllowUsers $username
SSHD
    install_packages openssh-server
    mkdir -p /run/sshd
    sshd -t || stop "The SSH settings are not valid"
    [[ $changed == no ]] || systemctl try-reload-or-restart ssh.service

    [[ -d $home/.ssh ]] || install -d -m 700 -o "$username" -g "$username" "$home/.ssh"
    [[ -e $home/.ssh/authorized_keys ]] ||
        install -m 600 -o "$username" -g "$username" /dev/null "$home/.ssh/authorized_keys"
}

setup_docker() {
    local codename
    codename=$(. /etc/os-release && echo "$VERSION_CODENAME")
    add_source docker https://download.docker.com/linux/ubuntu/gpg \
        9DC858229FC7DD38854AE2D88D81803C0EBFCD88 \
        https://download.docker.com/linux/ubuntu "$codename" stable
    install_packages docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

    if [[ " $(id -nG "$username") " != *" docker "* ]]; then
        usermod -aG docker "$username"
        log "Allowed $username to use docker"
    fi
}

setup_node() {
    add_source nodesource https://deb.nodesource.com/gpgkey/nodesource.gpg.key \
        6F71F525282841EEDAF851B42F59B5F99B1BE0B4 \
        "https://deb.nodesource.com/node_$node_version.x" nodistro main
    install_packages nodejs
}

setup_code_server() {
    local home=/home/$username config=/home/$username/.config/code-server/config.yaml deb
    if ! is_installed code-server; then
        log "Installing: code-server $code_server_version"
        deb=$(mktemp --suffix=.deb)
        curl -fsSL -o "$deb" </dev/null \
            "https://github.com/coder/code-server/releases/download/v$code_server_version/code-server_${code_server_version}_arm64.deb"
        echo "$code_server_sha256  $deb" | sha256sum --check --quiet || stop "code-server checksum mismatch"
        dpkg -i "$deb" >/dev/null
        rm -f "$deb"
    fi
    if [[ ! -e $config ]]; then
        install -d -m 755 -o "$username" -g "$username" "$home/.config" "$home/.config/code-server"
        write_file "$config" 600 <<CONFIG
bind-addr: 127.0.0.1:8080
auth: none
cert: false
disable-telemetry: true
CONFIG
        chown "$username:$username" "$config"
    fi
    systemctl enable --quiet --now "code-server@$username"
}

setup_caddy() {
    add_source caddy https://dl.cloudsmith.io/public/caddy/stable/gpg.key \
        65760C51EDEA2017CEA2CA15155B6D79CA56EA34 \
        https://dl.cloudsmith.io/public/caddy/stable/deb/debian any-version main
    install_packages caddy
}

setup_cloudflared() {
    local token=/etc/cloudflared/token changed=no
    add_source cloudflared https://pkg.cloudflare.com/cloudflare-main.gpg \
        CC94B39C77AE7342A68B89628A682D308D4E5E73 \
        https://pkg.cloudflare.com/cloudflared any main gpg
    install_packages cloudflared

    id cloudflared >/dev/null 2>&1 ||
        adduser --quiet --system --group --no-create-home --home /nonexistent cloudflared </dev/null
    [[ -d /etc/cloudflared ]] || install -d -m 755 /etc/cloudflared
    [[ -e $token ]] || install -m 640 -g cloudflared /dev/null "$token"

    write_file /etc/systemd/system/cloudflared.service 644 <<UNIT && changed=yes
[Unit]
Description=Cloudflare Tunnel
Wants=network-online.target
After=network-online.target
ConditionFileNotEmpty=$token

[Service]
Type=notify
User=cloudflared
NoNewPrivileges=yes
ProtectSystem=strict
ProtectHome=yes
PrivateTmp=yes
ExecStart=/usr/bin/cloudflared --no-autoupdate --metrics 127.0.0.1:20241 tunnel run --token-file $token
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
UNIT
    if [[ $changed == yes ]]; then
        systemctl daemon-reload
        systemctl try-restart cloudflared
    fi
    systemctl enable --quiet --now cloudflared
}

main() {
    trap 'echo "FAILED at line $LINENO" >&2' ERR
    username=${1:-}
    check_input
    remove_default_user
    create_user
    allow_sudo
    install_packages "${tools[@]}"
    setup_ssh
    setup_docker
    setup_node
    setup_code_server
    setup_caddy
    setup_cloudflared
    log "Done"
}

main "$@"
