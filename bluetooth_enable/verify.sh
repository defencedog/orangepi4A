#!/usr/bin/env bash
#
# Verify Orange Pi 4A Bluetooth modules (rfcomm/bnep/uhid), OPP (00001105),
# Desktop Computer Device Class, obexd, and KDE BlueDevil status.
#
set -euo pipefail

echo "=== 1. Loaded Kernel Modules ==="
lsmod | grep -E '^(rfcomm|bnep|uhid|bluetooth|hci_uart)\b' || true

echo
echo "=== 2. Kernel Interfaces (/proc/net/rfcomm & /dev/uhid) ==="
ls -la /proc/net/rfcomm /dev/uhid 2>&1 || true
echo "--- /proc/net/rfcomm ---"
cat /proc/net/rfcomm 2>&1 || true

echo
echo "=== 3. Host Chassis & Controller Class ==="
hostnamectl | grep -E 'Static hostname|Chassis|Icon name' || true
hciconfig -a 2>/dev/null | grep -E 'hci0:|BD Address|UP RUNNING|Class:|Service Classes|Device Class' || true

echo
echo "=== 4. Advertised Adapter UUIDs (check OBEX Object Push 00001105 & Handsfree) ==="
bluetoothctl show 2>/dev/null | grep -E 'Controller|Name:|Class:|Powered:|UUID:' || true

echo
echo "=== 5. User obex.service & KDE kded6 bluedevil ==="
systemctl --user is-active obex.service 2>&1 || true
if command -v qdbus6 >/dev/null 2>&1; then
    echo -n "kded6 bluedevil: "
    qdbus6 org.kde.kded6 /kded loadedModules 2>/dev/null | grep -x bluedevil || echo "NOT LOADED"
fi

echo
echo "=== 6. Recent bluetoothd Errors (since last restart) ==="
journalctl -u bluetooth --since '-5 min' --no-pager 2>/dev/null | grep -iE 'error|fail|unsupported|lacks' || echo "(no errors in last 5 min)"
