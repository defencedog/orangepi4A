#!/usr/bin/env bash
set -euo pipefail

# Manual helper to bind or unbind the native Linux ina2xx hwmon driver on Orange Pi 4A I2C4 (2503000.i2c)
# Keeps /boot/dtb generic so I2C4 and address 0x40 remain free for any other sensor.
#
# Usage:
#   sudo ./ina219-bind.sh [i2c_addr_hex] [shunt_uohm]   (defaults: 0x40 100000)
#   sudo ./ina219-bind.sh --unbind [i2c_addr_hex]       (default:  0x40)

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
    cat << 'EOF'
Usage:
  sudo ./ina219-bind.sh [i2c_addr] [shunt_uohm]   Bind ina219 and calibrate shunt (default: 0x40, 100000 uOhm)
  sudo ./ina219-bind.sh --unbind [i2c_addr]       Unbind ina219 and free the I2C address (default: 0x40)
EOF
    exit 0
fi

if [[ $EUID -ne 0 ]]; then
    echo "[ERR] Run with sudo: sudo $0 [--unbind] [0x40] [100000]" >&2
    exit 1
fi

UNBIND=0
if [[ "${1:-}" == "--unbind" ]]; then
    UNBIND=1
    shift
fi

ADDR="${1:-0x40}"
SHUNT_UOHM="${2:-100000}"

# Dynamically discover the i2c-* bus attached to 2503000.i2c (I2C4)
BUS=""
for b in /sys/bus/i2c/devices/i2c-*; do
    [[ -e "$b" ]] || continue
    if [[ "$(readlink -f "$b/device" 2>/dev/null || true)" == *"2503000.i2c"* ]]; then
        BUS="$(basename "$b" | sed 's/i2c-//')"
        break
    fi
done

if [[ -z "$BUS" ]]; then
    echo "[ERR] Could not find 2503000.i2c (I2C4) under /sys/bus/i2c/devices/." >&2
    echo "      Ensure the generic I2C4-enabled DTB is installed and rebooted." >&2
    exit 1
fi

ADDR_HEX="$(printf '%04x' "$((ADDR))")"
DEV_DIR="/sys/bus/i2c/devices/${BUS}-${ADDR_HEX}"

if [[ "$UNBIND" -eq 1 ]]; then
    if [[ -d "$DEV_DIR" ]]; then
        echo "$ADDR" > "/sys/bus/i2c/devices/i2c-${BUS}/delete_device"
        echo "[OK] Unbound ${BUS}-${ADDR_HEX} from i2c-${BUS} (address ${ADDR} is now free)."
    else
        echo "[INFO] Device ${BUS}-${ADDR_HEX} is not currently bound."
    fi
    exit 0
fi

modprobe ina2xx

if [[ ! -d "$DEV_DIR" ]]; then
    echo "ina219 ${ADDR}" > "/sys/bus/i2c/devices/i2c-${BUS}/new_device"
    sleep 0.2
else
    echo "[INFO] ${BUS}-${ADDR_HEX} is already bound."
fi

HWMON="$(ls -d "${DEV_DIR}/hwmon/hwmon"* 2>/dev/null | head -n 1 || true)"
if [[ -z "$HWMON" || ! -w "${HWMON}/shunt_resistor" ]]; then
    echo "[ERR] ina2xx hwmon directory not found under ${DEV_DIR}" >&2
    exit 1
fi

echo "$SHUNT_UOHM" > "${HWMON}/shunt_resistor"
echo "[OK] Bound ina219 at i2c-${BUS} (${ADDR}) -> ${HWMON}"
echo "     name=$(cat "${HWMON}/name"), shunt_resistor=$(cat "${HWMON}/shunt_resistor") uOhm"
