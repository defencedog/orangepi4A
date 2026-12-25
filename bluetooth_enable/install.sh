#!/usr/bin/env bash
#
# Install rfcomm.ko (with TTY), bnep.ko (with filters), and uhid.ko on Orange Pi 4A,
# configure boot autoload, set Desktop Computer Bluetooth class, and restart BlueZ/OBEX.
#
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "[ERR] Please run with sudo: sudo $0" >&2
    exit 1
fi

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KREL="$(uname -r)"
DEST="/lib/modules/${KREL}/extra"
MAIN_CONF="/etc/bluetooth/main.conf"

echo "================================================================"
echo "  Orange Pi 4A — Bluetooth Enablement Installer"
echo "  Kernel: ${KREL}"
echo "================================================================"

# 1. Verify module objects exist
for m in rfcomm bnep uhid; do
    if [[ ! -f "${HERE}/kernel/${m}/${m}.ko" ]]; then
        echo "[ERR] Missing ${HERE}/kernel/${m}/${m}.ko — run ./build.sh first." >&2
        exit 1
    fi
done

# 2. Install modules into /lib/modules/<krel>/extra/
echo "[1/7] Installing rfcomm.ko, bnep.ko, uhid.ko into ${DEST}..."
install -d "$DEST"
install -m 0644 "${HERE}/kernel/rfcomm/rfcomm.ko" "${DEST}/rfcomm.ko"
install -m 0644 "${HERE}/kernel/bnep/bnep.ko"     "${DEST}/bnep.ko"
install -m 0644 "${HERE}/kernel/uhid/uhid.ko"     "${DEST}/uhid.ko"

# Clean up any older duplicate copies from droidcam-cli/bluetooth-kmod if present
for dup in \
    "/lib/modules/${KREL}/kernel/net/bluetooth/rfcomm/rfcomm.ko" \
    "/lib/modules/${KREL}/kernel/net/bluetooth/bnep/bnep.ko" \
    "/etc/modules-load.d/droidcam-bluetooth.conf"; do
    if [[ -f "$dup" ]]; then
        echo "      Removing older duplicate: $dup"
        rm -f "$dup"
    fi
done

# 3. Rebuild module dependency maps
echo "[2/7] Running depmod -a ${KREL}..."
depmod -a "$KREL"

# 4. Configure boot-time module loading
echo "[3/7] Installing /etc/modules-load.d/bluetooth-opi4a.conf..."
install -m 0644 "${HERE}/config/bluetooth-opi4a.conf" /etc/modules-load.d/bluetooth-opi4a.conf

# 5. Load modules live
echo "[4/7] Loading modules (rfcomm, bnep, uhid)..."
modprobe rfcomm
modprobe bnep
modprobe uhid

# 6. Configure Desktop Computer Device Class (so Android doesn't treat host as audio-only)
echo "[5/7] Configuring Desktop Computer Bluetooth Device Class..."
if command -v hostnamectl >/dev/null 2>&1; then
    hostnamectl set-chassis desktop || true
fi

if [[ -f "$MAIN_CONF" ]]; then
    if ! grep -Eq '^\s*Class\s*=' "$MAIN_CONF"; then
        BACKUP="${MAIN_CONF}.bak.$(date +%Y%m%d-%H%M%S)"
        cp -p "$MAIN_CONF" "$BACKUP"
        echo "      Backed up ${MAIN_CONF} -> ${BACKUP}"
        if grep -Eq '^\s*#\s*Class\s*=' "$MAIN_CONF"; then
            sed -i '0,/^\s*#\s*Class\s*=.*/s//Class = 0x000104/' "$MAIN_CONF"
        else
            sed -i '/^\[General\]/a Class = 0x000104' "$MAIN_CONF"
        fi
        echo "      Set Class = 0x000104 in ${MAIN_CONF}"
    else
        echo "      Class already explicitly configured in ${MAIN_CONF}; leaving as-is."
    fi
fi

# 6. Install system-wide user obex.service drop-in (BlueZ 5.85 + KDE/no-EDS fix)
echo "[6/7] Installing /etc/systemd/user/obex.service.d/override.conf..."
install -d /etc/systemd/user/obex.service.d
install -m 0644 "${HERE}/config/obex-override.conf" /etc/systemd/user/obex.service.d/override.conf

# 7. Restart Bluetooth system daemon and user OBEX / BlueDevil agent
echo "[7/7] Restarting bluetooth.service and user obex.service..."
systemctl restart bluetooth.service
sleep 2
rfkill unblock bluetooth 2>/dev/null || true
bluetoothctl power on >/dev/null 2>&1 || true

TARGET_USER="${SUDO_USER:-}"
if [[ -n "$TARGET_USER" && "$TARGET_USER" != "root" ]]; then
    TARGET_UID="$(id -u "$TARGET_USER")"
    RT_DIR="/run/user/${TARGET_UID}"
    if [[ -S "${RT_DIR}/bus" ]]; then
        echo "      Reloading user systemd and restarting obex.service for user ${TARGET_USER}..."
        sudo -u "$TARGET_USER" \
            XDG_RUNTIME_DIR="$RT_DIR" \
            DBUS_SESSION_BUS_ADDRESS="unix:path=${RT_DIR}/bus" \
            systemctl --user daemon-reload || true
        sudo -u "$TARGET_USER" \
            XDG_RUNTIME_DIR="$RT_DIR" \
            DBUS_SESSION_BUS_ADDRESS="unix:path=${RT_DIR}/bus" \
            systemctl --user restart obex.service || true
        sleep 1
        if command -v qdbus6 >/dev/null 2>&1; then
            echo "      Reloading KDE kded6 bluedevil module to re-attach ObexAgent..."
            sudo -u "$TARGET_USER" \
                XDG_RUNTIME_DIR="$RT_DIR" \
                DBUS_SESSION_BUS_ADDRESS="unix:path=${RT_DIR}/bus" \
                qdbus6 org.kde.kded6 /kded unloadModule bluedevil >/dev/null 2>&1 || true
            sleep 1
            sudo -u "$TARGET_USER" \
                XDG_RUNTIME_DIR="$RT_DIR" \
                DBUS_SESSION_BUS_ADDRESS="unix:path=${RT_DIR}/bus" \
                qdbus6 org.kde.kded6 /kded loadModule bluedevil >/dev/null 2>&1 || true
        fi
    fi
fi

echo
echo "================================================================"
echo "[OK] Installation complete. Run ./verify.sh as your normal user to verify."
echo "================================================================"
