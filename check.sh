#!/usr/bin/env bash
set -euo pipefail

required_commands=(
    bash
    bc
    bison
    flex
    gcc
    gettext
    lzma
    make
    msgfmt
)

for command_name in "${required_commands[@]}"; do
    command -v "$command_name" >/dev/null
done

test "$(make --version | awk 'NR == 1 { print $3 }')" = "3.81"
dpkg-query -W -f='${Status}\n' libncurses5-dev | grep -q '^install ok installed$'
dpkg-query -W -f='${Status}\n' zlib1g-dev | grep -q '^install ok installed$'

cd /sdk
source ./env.sh
command -v arm-histbv320-linux-gcc >/dev/null
test "$HISI_LINUX_ENV" = "ok"
arm-histbv320-linux-gcc --version | sed -n '1p'
make --version | sed -n '1p'

printf 'HiSTB build environment is ready.\n'
