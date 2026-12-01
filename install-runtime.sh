#!/usr/bin/env bash
set -euo pipefail

if command -v podman >/dev/null 2>&1 || command -v docker >/dev/null 2>&1; then
    echo "A container runtime is already installed."
    exit 0
fi

if command -v apt-get >/dev/null 2>&1; then
    sudo -A apt-get update
    sudo -A apt-get install -y podman git
    exit 0
fi

echo "error: this helper supports apt-get-based distributions only" >&2
exit 1
