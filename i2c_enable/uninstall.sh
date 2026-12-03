#!/usr/bin/env bash
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "[ERR] Please run with sudo: sudo ./uninstall.sh" >&2
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DTB_PATH="/boot/dtb/allwinner/sun55i-t527-orangepi-4a-audio.dtb"

"${SCRIPT_DIR}/scripts/ina219-bind.sh" --unbind 0x40 2>/dev/null || true

if [[ -f "${DTB_PATH}.bak.pre_i2c" ]]; then
    cp -a "${DTB_PATH}.bak.pre_i2c" "$DTB_PATH"
    sync
    echo "[OK] Restored ${DTB_PATH} from ${DTB_PATH}.bak.pre_i2c (reboot to apply)."
else
    echo "[WARN] Backup ${DTB_PATH}.bak.pre_i2c not found; DTB left untouched."
fi
