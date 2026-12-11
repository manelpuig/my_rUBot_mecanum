#!/usr/bin/env bash
set -euo pipefail

# Run as the normal Pi user, from a checkout containing this script.
if [[ $EUID -eq 0 ]]; then
    echo 'Run this script as the Pi user, without sudo.' >&2
    exit 1
fi
if [[ $(dpkg --print-architecture) != arm64 ]] || ! grep -q '^VERSION_ID="22.04"' /etc/os-release; then
    echo 'This installer requires Ubuntu Server 22.04 ARM64.' >&2
    exit 1
fi

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
source_repo=$(cd -- "$script_dir/../../.." && pwd)
target_repo=/opt/rubot/my_rUBot_mecanum
target_dir=$target_repo/tools/Docker/robot
image=manelpuig/ros2-humble-ub-rubot:orbbec-usbcam

if [[ "$source_repo" != "$target_repo" ]] && [[ -n $(git -C "$source_repo" status --porcelain -- tools/Docker/robot ':!tools/Docker/robot/.env.robot') ]]; then
    echo 'Commit the changes in tools/Docker/robot before running the installer from this checkout.' >&2
    exit 1
fi

echo 'The student SSH password will be 0000. Use only on a trusted network.'
[[ -f "$script_dir/.env.robot" ]] || { echo 'Missing .env.robot; configure it first.' >&2; exit 1; }

sudo -v
sudo apt-get update
sudo apt-get install -y ca-certificates curl git openssl
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc
printf '%s\n' 'Types: deb' 'URIs: https://download.docker.com/linux/ubuntu' 'Suites: jammy' 'Components: stable' 'Architectures: arm64' 'Signed-By: /etc/apt/keyrings/docker.asc' | sudo tee /etc/apt/sources.list.d/docker.sources >/dev/null
sudo apt-get update
sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo systemctl enable --now docker

if [[ "$source_repo" != "$target_repo" ]]; then
    if [[ -e "$target_repo" ]]; then
        echo "$target_repo already exists. Run its installer directly to avoid overwriting it." >&2
        exit 1
    fi
    sudo install -d -o "$(id -un)" -g "$(id -gn)" /opt/rubot
    git clone --no-hardlinks "$source_repo" "$target_repo"
    cp -- "$script_dir/.env.robot" "$target_dir/.env.robot"
    echo 'The clone contains committed files only. Commit all required changes before running the installer.'
fi
cd "$target_dir"
image=$(sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml config --images | head -n 1)
sudo install -d -m 0700 /etc/rubot /etc/rubot/ssh
if ! sudo test -f /etc/rubot/ssh/ssh_host_ed25519_key; then
    sudo ssh-keygen -q -t ed25519 -N '' -f /etc/rubot/ssh/ssh_host_ed25519_key
fi
if ! sudo test -f /etc/rubot/student-password.hash; then
    printf '0000\n' | sudo sh -c 'umask 077; openssl passwd -6 -stdin > /etc/rubot/student-password.hash'
else
    echo 'Keeping the existing student password hash.'
fi

sudo docker build --platform linux/arm64 -t "$image" .
sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml run --rm --no-deps rubot-admin build-admin
sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml up -d
sudo install -m 0644 rubot.service /etc/systemd/system/rubot.service
sudo systemctl daemon-reload
sudo systemctl enable rubot.service
sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml ps
echo 'Installation complete. Admin: SSH to the Pi, then sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml exec rubot-admin bash.'
echo 'Student: ssh -p 2223 student@<RUBOT_LAN_IP from .env.robot>'
echo 'Image built locally. To publish: sudo docker login --username manelpuig; sudo docker push '"$image"
