#!/usr/bin/env bash
#
# Roll back the Orange Pi 4A Bluetooth enablement modules and config changes.
#
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "[ERR] Please run with sudo: sudo $0" >&2
    exit 1
fi

KREL="$(uname -r)"
DEST="/lib/modules/${KREL}/extra"
MAIN_CONF="/etc/bluetooth/main.conf"

echo "[1/4] Stopping bluetooth.service and unloading modules..."
systemctl stop bluetooth.service || true
sleep 1
modprobe -r rfcomm 2>/dev/null || true
modprobe -r bnep   2>/dev/null || true
modprobe -r uhid   2>/dev/null || true

echo "[2/4] Removing installed modules, autoload config, and obex drop-in..."
rm -f "${DEST}/rfcomm.ko" "${DEST}/bnep.ko" "${DEST}/uhid.ko"
rm -f /etc/modules-load.d/bluetooth-opi4a.conf
rm -f /etc/systemd/user/obex.service.d/override.conf
rmdir /etc/systemd/user/obex.service.d 2>/dev/null || true
depmod -a "$KREL"

echo "[3/4] Restoring /etc/bluetooth/main.conf backup (if found)..."
LATEST_BAK="$(ls -1t "${MAIN_CONF}".bak.* 2>/dev/null | head -n 1 || true)"
if [[ -n "$LATEST_BAK" ]]; then
    cp -p "$LATEST_BAK" "$MAIN_CONF"
    echo "      Restored ${MAIN_CONF} from ${LATEST_BAK}"
fi

echo "[4/4] Restarting bluetooth.service..."
systemctl start bluetooth.service || true
echo "[OK] Rollback complete."
