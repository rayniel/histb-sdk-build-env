#!/bin/bash
set -euo pipefail

if [[ ! -f /sdk/env.sh ]]; then
    echo "error: /sdk does not contain the HiSTB SDK (missing env.sh)" >&2
    exit 1
fi

cd /sdk
source ./env.sh

if [[ $# -eq 0 ]]; then
    set -- make build -j "${JOBS:-2}"
fi

exec "$@"
