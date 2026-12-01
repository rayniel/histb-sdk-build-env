#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
SDK_DIR=$(cd "${SDK_DIR:-"$SCRIPT_DIR/.."}" && pwd)
IMAGE=${HISTB_IMAGE:-histb-sdk:trusty}

if command -v podman >/dev/null 2>&1; then
    RUNTIME=podman
    USER_FLAGS=(--userns=keep-id)
elif command -v docker >/dev/null 2>&1; then
    RUNTIME=docker
    USER_FLAGS=(--user "$(id -u):$(id -g)")
else
    echo "error: install Podman or Docker first" >&2
    exit 1
fi

build_image() {
    "$RUNTIME" build --tag "$IMAGE" "$SCRIPT_DIR"
}

case "${1:-}" in
    --build-image)
        build_image
        exit 0
        ;;
    --shell)
        shift
        set -- bash "$@"
        ;;
esac

if ! "$RUNTIME" image inspect "$IMAGE" >/dev/null 2>&1; then
    build_image
fi

mkdir -p /tmp/histb-build-home

TTY_FLAGS=(-i)
if [[ -t 1 ]]; then
    TTY_FLAGS+=(-t)
fi

"$RUNTIME" run --rm "${TTY_FLAGS[@]}" \
    "${USER_FLAGS[@]}" \
    --env HOME=/tmp/histb-build-home \
    --env JOBS="${JOBS:-2}" \
    --volume "$SCRIPT_DIR:/build-env:ro" \
    --volume "$SDK_DIR:/sdk" \
    "$IMAGE" "$@"
