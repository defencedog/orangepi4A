#!/usr/bin/env bash
set -euo pipefail

echo "================================================================"
echo "  Orange Pi 4A (Allwinner T527) — Generic I2C4 DTB Installer"
echo "================================================================"

if [[ $EUID -ne 0 ]]; then
    echo "[ERR] Please run this installer with sudo: sudo ./install.sh" >&2
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DTB_PATH="/boot/dtb/allwinner/sun55i-t527-orangepi-4a-audio.dtb"

echo "[1/2] Backing up and installing generic I2C4 + PWM8 + G2D Device Tree Blob..."
if [[ -f "$DTB_PATH" && ! -f "${DTB_PATH}.bak.pre_i2c" ]]; then
    cp -a "$DTB_PATH" "${DTB_PATH}.bak.pre_i2c"
    echo "      Backed up previous DTB to ${DTB_PATH}.bak.pre_i2c"
fi
install -m 0644 "${SCRIPT_DIR}/dtb/sun55i-t527-orangepi-4a-audio.dtb" "$DTB_PATH"
sync

echo "[2/2] Verification..."
md5sum "$DTB_PATH" "${SCRIPT_DIR}/dtb/sun55i-t527-orangepi-4a-audio.dtb"

echo
echo "================================================================"
echo "[SUCCESS] Generic I2C4 DTB installed (G2D + PWM8 preserved)."
echo "Power off / reboot to activate I2C4 (2503000.i2c), then run:"
echo "  i2cdetect -y 1"
echo "  sudo ./scripts/ina219-bind.sh"
echo "  ./scripts/ina219-read.sh"
echo "================================================================"
