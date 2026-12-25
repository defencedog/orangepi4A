#!/usr/bin/env bash
#
# Build out-of-tree Bluetooth & HID kernel modules (rfcomm with TTY, bnep, uhid)
# for the running Orange Pi 4A kernel.
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KREL="$(uname -r)"
KDIR="/lib/modules/${KREL}/build"

if [[ ! -d "$KDIR" ]]; then
    echo "[ERR] Kernel build directory not found: $KDIR" >&2
    echo "      Install matching linux-headers-${KREL} first." >&2
    exit 1
fi

for m in rfcomm bnep uhid; do
    echo "================================================================"
    echo "  Building ${m}.ko against ${KREL}"
    echo "================================================================"
    make -C "$KDIR" M="${HERE}/kernel/${m}" modules
    echo
    modinfo "${HERE}/kernel/${m}/${m}.ko" | grep -E '^(filename|version|description|vermagic|depends|alias):' || true
    echo
done

echo "================================================================"
echo "[OK] Built modules and SHA-256 checksums:"
ls -lh "${HERE}/kernel/rfcomm/rfcomm.ko" "${HERE}/kernel/bnep/bnep.ko" "${HERE}/kernel/uhid/uhid.ko"
sha256sum "${HERE}/kernel/rfcomm/rfcomm.ko" "${HERE}/kernel/bnep/bnep.ko" "${HERE}/kernel/uhid/uhid.ko"
echo "================================================================"
