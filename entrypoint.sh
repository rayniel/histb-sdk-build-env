#!/bin/bash
set -euo pipefail

if [[ ! -f /sdk/env.sh ]]; then
    echo "error: /sdk does not contain the HiSTB SDK (missing env.sh)" >&2
    exit 1
fi

cd /sdk
source ./env.sh
export PATH="/build-env/bin:$PATH"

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

kernel_toolchain() {
    if [[ "$(sdk_cfg CFG_HI_CPU_ARCH)" == "arm64" ]]; then
        sdk_cfg CFG_HI_AARCH64_TOOLCHAINS_NAME
    else
        sdk_cfg CFG_HI_ARM_TOOLCHAINS_NAME
    fi
}

load_default_kernel_config() {
    local kernel source output toolchain
    kernel=$(sdk_cfg CFG_HI_KERNEL_VERSION)
    source="/sdk/source/kernel/$kernel"
    output=$(kernel_output_dir)
    toolchain=$(kernel_toolchain)

    mkdir -p "$output"
    make -C "$source" \
        ARCH="$(sdk_cfg CFG_HI_CPU_ARCH)" \
        CROSS_COMPILE="$toolchain-" \
        O="$output" \
        "$(sdk_cfg CFG_HI_KERNEL_CFG)"
    if [[ "$(sdk_cfg CFG_HI_TEE_SUPPORT)" == "y" ]]; then
        make -C source/kernel tee_config
    fi
    make -C source/kernel pcie_config
    make -C "$source" \
        ARCH="$(sdk_cfg CFG_HI_CPU_ARCH)" \
        CROSS_COMPILE="$toolchain-" \
        O="$output" \
        oldconfig
}

prepare_kernel_if_needed() {
    local kernel source output
    kernel=$(sdk_cfg CFG_HI_KERNEL_VERSION)
    source="/sdk/source/kernel/$kernel"
    output=$(kernel_output_dir)
    if [[ ! -d "/sdk/source/kernel/$(sdk_cfg CFG_HI_KERNEL_VERSION)" ]]; then
        echo "Kernel source is not extracted; preparing it."
        make -C source/kernel prepare
    elif [[ ! -f "$output/.config" ]]; then
        echo "Kernel .config is missing; loading the defconfig without overwriting the source tree."
        load_default_kernel_config
    fi
}

kernel_patch_differences() {
    local kernel patch src relative status=0
    kernel=$(sdk_cfg CFG_HI_KERNEL_VERSION)
    patch="/sdk/source/kernel/$kernel.patch"
    src="/sdk/source/kernel/$kernel"
    if [[ ! -d "$patch" || ! -d "$src" ]]; then
        echo "error: kernel patch tree or source tree is missing" >&2
        return 1
    fi
    while IFS= read -r -d '' file; do
        relative=${file#"$patch/"}
        if [[ ! -f "$src/$relative" ]]; then
            printf 'MISSING %s\n' "$relative"
            status=1
        elif ! cmp -s "$file" "$src/$relative"; then
            printf '%s\n' "$relative"
            status=1
        fi
    done < <(find "$patch" -type f -print0)
    return "$status"
}

if [[ "${1:-}" == "--kernel-check-patch" ]]; then
    echo "Checking local kernel source modifications against the SDK patch overlay..."
    if kernel_patch_differences; then
        echo "No differences found."
    else
        status=$?
        if [[ $status -ne 1 ]]; then
            exit "$status"
        fi
        echo "Differences listed above would be overwritten by the original SDK prepare target." >&2
        exit 1
    fi
    exit 0
fi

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

if [[ "${1:-}" == "--kernel-resetconfig" ]]; then
    shift
    config="$(kernel_output_dir)/.config"
    rm -f "$config"
    prepare_kernel_if_needed
    echo "Reset kernel configuration to $(sdk_cfg CFG_HI_KERNEL_CFG)."
    exit 0
fi

if [[ "${1:-}" == "--kernel-saveconfig" ]]; then
    shift
    config="$(kernel_output_dir)/.config"
    if [[ ! -f "$config" ]]; then
        echo "error: kernel .config does not exist; run --kernel-menuconfig first" >&2
        exit 1
    fi
    destination=${1:-kernel-config.$(sdk_cfg CFG_HI_CHIP_TYPE)}
    if [[ "$destination" != /* ]]; then
        destination="/sdk/$destination"
    fi
    mkdir -p "$(dirname "$destination")"
    cp "$config" "$destination"
    echo "Saved kernel config to $destination"
    exit 0
fi

if [[ "${1:-}" == "--kernel-restoreconfig" ]]; then
    shift
    source_config=${1:-}
    if [[ -z "$source_config" ]]; then
        echo "usage: --kernel-restoreconfig <config-file>" >&2
        exit 2
    fi
    if [[ "$source_config" != /* ]]; then
        source_config="/sdk/$source_config"
    fi
    if [[ ! -f "$source_config" ]]; then
        echo "error: config file not found: $source_config" >&2
        exit 1
    fi
    output=$(kernel_output_dir)
    mkdir -p "$output"
    cp "$source_config" "$output/.config"
    echo "Restored kernel config to $output/.config"
    toolchain=$(kernel_toolchain)
    make -C "source/kernel/$(sdk_cfg CFG_HI_KERNEL_VERSION)" \
        ARCH="$(sdk_cfg CFG_HI_CPU_ARCH)" \
        CROSS_COMPILE="$toolchain-" \
        O="$output" \
        oldconfig
    exit 0
fi

if [[ "${1:-}" == "--build" ]]; then
    shift
    if [[ $# -eq 0 ]]; then
        set -- -j "${JOBS:-2}"
    fi
    prepare_kernel_if_needed
    set -- make build "$@"
fi

if [[ $# -eq 0 ]]; then
    prepare_kernel_if_needed
    set -- make build -j "${JOBS:-2}"
fi

exec "$@"
