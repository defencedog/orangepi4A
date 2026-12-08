#!/usr/bin/env bash
#
# Rebuild the RFCOMM and BNEP kernel modules for the *running* kernel.
#
# These modules are not shipped by the Orange Pi 4A kernel because it was
# built with CONFIG_BT_RFCOMM and CONFIG_BT_BNEP disabled.  The sources in
# this folder are the unmodified upstream files, copied verbatim from the
# matching kernel source tree that ships as the installed headers package:
#
#   /usr/src/linux-headers-$(uname -r)/net/bluetooth/{rfcomm,bnep}/
#
# Because that headers package is a full kernel source tree, the modules are
# built out-of-tree and end up with the exact vermagic of the running kernel.
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KDIR="/lib/modules/$(uname -r)/build"

if [[ ! -d "$KDIR" ]]; then
    echo "[ERR] Kernel build tree not found: $KDIR" >&2
    echo "      Install the matching linux-headers package first." >&2
    exit 1
fi

for m in rfcomm bnep; do
    echo "================================================================"
    echo "  Building $m.ko  against $(uname -r)"
    echo "================================================================"
    make -C "$KDIR" M="$HERE/$m" modules
    echo
    modinfo "$HERE/$m/$m.ko" | grep -E '^(filename|version|vermagic|depends):' || true
    echo
done

echo "[OK] Modules rebuilt:"
ls -l "$HERE"/rfcomm/rfcomm.ko "$HERE"/bnep/bnep.ko
