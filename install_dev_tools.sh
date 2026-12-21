#!/usr/bin/env bash
set -e

# Перевірка дистрибутива Linux
. /etc/os-release

if [[ "$ID" != "ubuntu" && "$ID" != "debian" ]]; then
    echo "This script supports Ubuntu and Debian."
    exit 1
fi

# Docker та Docker Compose
docker_packages=()

if command -v docker >/dev/null 2>&1 && command -v dockerd >/dev/null 2>&1; then
    echo "Docker is already installed."
else
    docker_packages+=(docker-ce docker-ce-cli containerd.io docker-buildx-plugin)
    echo "Docker will be installed."
fi

if docker compose version >/dev/null 2>&1 || docker-compose --version >/dev/null 2>&1; then
    echo "Docker Compose is already installed."
else
    docker_packages+=(docker-compose-plugin)
    echo "Docker Compose will be installed."
fi

if (( ${#docker_packages[@]} > 0 )); then
    if [[ ! -f /etc/apt/sources.list.d/docker.sources && ! -f /etc/apt/sources.list.d/docker.list ]]; then
        sudo apt-get update
        sudo apt-get install -y ca-certificates curl
        sudo install -m 0755 -d /etc/apt/keyrings
        sudo curl -fsSL "https://download.docker.com/linux/${ID}/gpg" -o /etc/apt/keyrings/docker.asc
        sudo chmod a+r /etc/apt/keyrings/docker.asc

        sudo tee /etc/apt/sources.list.d/docker.sources >/dev/null <<EOF
Types: deb
URIs: https://download.docker.com/linux/${ID}
Suites: ${VERSION_CODENAME}
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
EOF
    fi

    sudo apt-get update
    sudo apt-get install -y "${docker_packages[@]}"
fi

# Python 3.9 або новіший
if python3 -c 'import sys; sys.exit(sys.version_info < (3, 9))' 2>/dev/null; then
    echo "Python 3.9 or newer is already installed."
else
    sudo apt-get update
    sudo apt-get install -y python3

    if ! python3 -c 'import sys; sys.exit(sys.version_info < (3, 9))'; then
        echo "Python 3.9 or newer is required. Please use a supported distribution."
        exit 1
    fi
fi

# Django через pip у віртуальному середовищі
venv_dir="$HOME/.venvs/devops"

if python3 -m django --version >/dev/null 2>&1; then
    echo "Django is already installed."
    django_python=python3
else
    if [[ ! -x "$venv_dir/bin/python" ]] || ! "$venv_dir/bin/python" -m pip --version >/dev/null 2>&1; then
        sudo apt-get update
        sudo apt-get install -y python3-venv
        python3 -m venv "$venv_dir"
    fi

    django_python="$venv_dir/bin/python"

    if "$django_python" -m django --version >/dev/null 2>&1; then
        echo "Django is already installed."
    else
        "$django_python" -m pip install Django
    fi
fi

# Перевірка встановлених версій
echo
echo "Installed tools:"
docker --version

if docker compose version >/dev/null 2>&1; then
    docker compose version
else
    docker-compose --version
fi

python3 --version
printf "Django "
"$django_python" -m django --version
echo "All required tools are installed."
