#!/usr/bin/env bash
#
# Install the RFCOMM and BNEP kernel modules system-wide and make them load at
# boot.  Adds the Bluetooth Hands-Free (HFP/HSP) and PAN profiles back to the
# Orange Pi 4A kernel.
#
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "[ERR] Please run this installer with sudo: sudo ./install.sh" >&2
    exit 1
fi

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KREL="$(uname -r)"
DEST="/lib/modules/$KREL/kernel/net/bluetooth"

echo "================================================================"
echo "  Orange Pi 4A — Bluetooth RFCOMM + BNEP module installer"
echo "  Kernel: $KREL"
echo "================================================================"

# 1. Install the module objects into the kernel's module tree.
echo "[1/4] Installing module objects..."
install -d "$DEST/rfcomm" "$DEST/bnep"
install -m 0644 "$HERE/rfcomm/rfcomm.ko" "$DEST/rfcomm/rfcomm.ko"
install -m 0644 "$HERE/bnep/bnep.ko"     "$DEST/bnep/bnep.ko"

# 2. Refresh the module dependency database.
echo "[2/4] Running depmod for $KREL..."
depmod -a "$KREL"

# 3. Load the modules at every boot.
echo "[3/4] Installing /etc/modules-load.d/droidcam-bluetooth.conf..."
cat > /etc/modules-load.d/droidcam-bluetooth.conf <<'EOF'
# Bluetooth RFCOMM (HFP/HSP headset audio) and BNEP (PAN) for DroidCam audio.
rfcomm
bnep
EOF

# 4. Load now and restart BlueZ so it (re)registers the Hands-Free service.
echo "[4/4] Loading modules and restarting bluetooth..."
modprobe rfcomm 2>/dev/null || true
modprobe bnep   2>/dev/null || true
systemctl restart bluetooth || true
sleep 3
rfkill unblock bluetooth 2>/dev/null || true
bluetoothctl power on >/dev/null 2>&1 || true

echo
echo "================================================================"
echo "[SUCCESS] Installed. Verification:"
lsmod | grep -E '^(rfcomm|bnep)\b' || echo '  (modules not shown by lsmod)'
echo
echo "Adapter HFP/HSP UUIDs (should list 'Handsfree' and 'Handsfree Audio Gateway'):"
bluetoothctl show 2>/dev/null | grep -iE 'Handsfree|Headset' || true
echo
echo "To rebuild after a kernel update run:  ./build.sh && sudo ./install.sh"
echo "================================================================"
