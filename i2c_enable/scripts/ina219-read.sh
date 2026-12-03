#!/usr/bin/env bash
set -euo pipefail

# Standalone INA219 power/voltage/current monitor via native Linux ina2xx hwmon driver
# Reads /sys/class/hwmon/hwmon* (no sudo required)
#
# Usage:
#   ./ina219-read.sh              # live refresh every 1s
#   ./ina219-read.sh 2            # live refresh every 2s
#   ./ina219-read.sh --once       # print a single reading and exit (alias: -1)
#   ./ina219-read.sh --csv        # continuous CSV output (timestamp,bus_v,curr_a,power_w,shunt_mv)
#   ./ina219-read.sh --csv --once # single CSV row

INTERVAL=1
RUN_ONCE=false
CSV_MODE=false

for arg in "$@"; do
    case "$arg" in
        -h|--help)
            cat << 'EOF'
Usage: ./ina219-read.sh [options] [interval_sec]

Options:
  -1, --once     Print a single measurement and exit
  --csv          Output CSV (timestamp,bus_v,curr_a,power_w,shunt_mv)
  -h, --help     Show this help message

Examples:
  ./ina219-read.sh --once
  ./ina219-read.sh 2
  ./ina219-read.sh --csv 1 > power_log.csv
EOF
            exit 0
            ;;
        -1|--once)
            RUN_ONCE=true
            ;;
        --csv)
            CSV_MODE=true
            ;;
        *)
            if [[ "$arg" =~ ^[0-9]+([.][0-9]+)?$ ]]; then
                INTERVAL="$arg"
            else
                echo "[ERR] Unknown argument: $arg (use --help)" >&2
                exit 1
            fi
            ;;
    esac
done

find_ina219_hwmon() {
    local d name
    for d in /sys/class/hwmon/hwmon*; do
        [[ -r "$d/name" ]] || continue
        read -r name < "$d/name" 2>/dev/null || continue
        if [[ "$name" == "ina219" ]]; then
            echo "$d"
            return 0
        fi
    done
    return 1
}

HWMON="$(find_ina219_hwmon || true)"
if [[ -z "$HWMON" ]]; then
    echo "[ERR] No ina219 hwmon device found under /sys/class/hwmon/." >&2
    echo "      Ensure ina2xx is loaded and bound to your I2C4 bus (e.g. 0x40)." >&2
    exit 1
fi

read_sample() {
    local bus_mv=0 curr_ma=0 pwr_uw=0 shunt_mv=0 rshunt_uohm=100000
    [[ -r "$HWMON/in1_input" ]] && read -r bus_mv < "$HWMON/in1_input"
    [[ -r "$HWMON/curr1_input" ]] && read -r curr_ma < "$HWMON/curr1_input"
    [[ -r "$HWMON/power1_input" ]] && read -r pwr_uw < "$HWMON/power1_input"
    [[ -r "$HWMON/in0_input" ]] && read -r shunt_mv < "$HWMON/in0_input"
    [[ -r "$HWMON/shunt_resistor" ]] && read -r rshunt_uohm < "$HWMON/shunt_resistor"

    local ts
    ts="$(date "+%Y-%m-%d %H:%M:%S")"

    if [[ "$CSV_MODE" = true ]]; then
        awk -v ts="$ts" -v bv="$bus_mv" -v ca="$curr_ma" -v pw="$pwr_uw" -v smv="$shunt_mv" \
            'BEGIN { printf "%s,%.3f,%.3f,%.3f,%d\n", ts, bv/1000.0, ca/1000.0, pw/1000000.0, smv }'
    else
        awk -v ts="$ts" -v bv="$bus_mv" -v ca="$curr_ma" -v pw="$pwr_uw" -v smv="$shunt_mv" -v rs="$rshunt_uohm" \
            'BEGIN {
                printf "[%s] Bus: %6.3f V | Curr: %6.3f A (%4d mA) | Power: %6.3f W | Shunt: %3d mV (R=%.3f Ohm)\n",
                    ts, bv/1000.0, ca/1000.0, ca, pw/1000000.0, smv, rs/1000000.0
            }'
    fi
}

trap 'exit 0' INT TERM

if [[ "$CSV_MODE" = true ]]; then
    echo "timestamp,bus_v,curr_a,power_w,shunt_mv"
fi

while true; do
    read_sample
    if [[ "$RUN_ONCE" = true ]]; then
        break
    fi
    sleep "$INTERVAL" &
    wait $! || true
done
