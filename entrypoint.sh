#!/bin/bash
set -euo pipefail

if [[ ! -f /sdk/env.sh ]]; then
    echo "error: /sdk does not contain the HiSTB SDK (missing env.sh)" >&2
    exit 1
fi

cd /sdk
source ./env.sh

sdk_cfg() {
    awk -F= -v key="$1" '$1 == key { value = $2; sub(/[[:space:]]*#.*/, "", value); print value; exit }' cfg.mak
}

kernel_output_dir() {
    local chip out kernel arch obj
    chip=$(sdk_cfg CFG_HI_CHIP_TYPE)
    out=$(sdk_cfg CFG_HI_OUT_DIR)
    kernel=$(sdk_cfg CFG_HI_KERNEL_VERSION)
    arch=$(sdk_cfg CFG_HI_CPU_ARCH)
    obj=obj
    if [[ "$arch" == "arm64" ]]; then
        obj=obj64
    fi
    printf '/sdk/out/%s/%s/%s/source/kernel/%s\n' "$chip" "$out" "$obj" "$kernel"
}

prepare_kernel_if_needed() {
    if [[ ! -f "$(kernel_output_dir)/.config" ]]; then
        echo "No kernel .config found; preparing kernel configuration."
        make -C source/kernel prepare
    fi
}

if [[ "${1:-}" == "--kernel-menuconfig" ]]; then
    shift
    prepare_kernel_if_needed
    exec make -C source/kernel -o prepare menuconfig "$@"
fi

if [[ "${1:-}" == "--kernel-build" ]]; then
    shift
    prepare_kernel_if_needed
    exec make -C source/kernel -o prepare all "$@"
fi

if [[ "${1:-}" == "--build" ]]; then
    shift
    if [[ $# -eq 0 ]]; then
        set -- -j "${JOBS:-2}"
    fi
    if [[ -f "$(kernel_output_dir)/.config" ]]; then
        set -- make -o prepare build "$@"
    else
        echo "No kernel .config found; the SDK will generate the default configuration."
        set -- make build "$@"
    fi
fi

if [[ $# -eq 0 ]]; then
    if [[ -f "$(kernel_output_dir)/.config" ]]; then
        set -- make -o prepare build -j "${JOBS:-2}"
    else
        echo "No kernel .config found; the SDK will generate the default configuration."
        set -- make build -j "${JOBS:-2}"
    fi
fi

exec "$@"
