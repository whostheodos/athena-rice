#!/usr/bin/env bash
# Start the shell. Software rendering by default, it works everywhere (VMs too).
# ATHENA_GPU=1 scripts/bar.sh uses the GPU.
set -euo pipefail

export ATHENA_REPO="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"

if [ "${ATHENA_GPU:-0}" != "1" ]; then
    export QT_QUICK_BACKEND=software
    export QS_DISABLE_DMABUF=1
fi

exec qs -c athena "$@"
