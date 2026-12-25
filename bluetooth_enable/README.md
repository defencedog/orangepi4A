# Orange Pi 4A — Complete Bluetooth Enablement Suite (`rfcomm` + TTY, `bnep`, `uhid`, OBEX OPP & Desktop Class)

Out-of-tree Linux `6.18.44` kernel modules and userspace fixes that restore full Bluetooth functionality on the **Orange Pi 4A (Allwinner T527, BCM4345C5)** running **Ubuntu 26.04 LTS (`AurealNix Kubuntu 0.4.1`)**:

| Component | Restores |
| :--- | :--- |
| **`rfcomm.ko`** (`CONFIG_BT_RFCOMM` + `CONFIG_BT_RFCOMM_TTY`) | RFCOMM sockets & `/dev/rfcomm*` TTYs → **OBEX Object Push (OPP `00001105`)**, **OBEX File Transfer (`00001106`)**, **HFP/HSP Hands-Free (`0000111e` / `0000111f`)**, SPP serial ports |
| **`bnep.ko`** (`CONFIG_BT_BNEP` + multicast & protocol filters) | Bluetooth Network Encapsulation Protocol → **Bluetooth PAN / tethering (`bnep0`)** |
| **`uhid.ko`** (`CONFIG_UHID`) | `/dev/uhid` userspace HID interface → **Bluetooth LE HID (HoG) mice & keyboards** |
| **`obex.service` drop-in (`-P irmc,pbap`)** | Fixes a BlueZ 5.85 + KDE/Kubuntu bug where missing `evolution-source-registry.service` causes `obexd` to never register `00001105` (OPP) or `00001106` (FTP) |
| **Desktop Chassis & Class (`0x000104`)** | Changes controller Device Class from `0x0c0000` (`Miscellaneous`, audio-only) to `0x7c0104` (`Computer, Desktop workstation` with `Object Transfer`), so Android phones (e.g. Samsung S23) show the host for file sharing rather than as an audio-only speaker |

---

## Root Cause Analysis (Why Phone → Orange Pi 4A File Transfers Failed)

Three stacked issues prevented an Android phone (tested with Samsung Galaxy S23 FE) from sending files to the Orange Pi 4A even though outbound `opi4a → phone` transfers worked:

1. **Missing `rfcomm.ko` in kernel `6.18.44-g61025ec85b88`** (`CONFIG_BT_RFCOMM`, `CONFIG_BT_BNEP`, and `CONFIG_UHID` were all unset):
   - Outbound `opi4a → phone` worked because Android advertises GOEP 2.0 OBEX over **L2CAP** (`l2cap` is built into `bluetooth.ko`).
   - Inbound `phone → opi4a` requires `obexd` to register an **RFCOMM** server for OPP (`00001105`); without `rfcomm.ko`, `socket(STREAM, RFCOMM)` fails with `EPROTONOSUPPORT (93)`.
2. **BlueZ 5.85 `obexd` + Kubuntu (no GNOME Evolution Data Server) race bug:**
   - On Kubuntu without `evolution-data-server`, `obexd`'s `irmc` and `pbap` server plugins call `e_source_registry_new_sync()` synchronously inside `plugin_init()`. That spins a nested GLib main loop that fires `obexd/plugins/bluetooth.c:name_acquired()` **before** `obex_server_init()` populates the server list — silently skipping `RegisterProfile` for `00001105` (OPP) and `00001106` (FTP).
   - Passing `-P irmc,pbap` in `/etc/systemd/user/obex.service.d/override.conf` skips those unused EDS server plugins (while keeping client PBAP `0000112e` intact) and immediately registers OPP (`00001105`) and FTP (`00001106`).
3. **Audio-only Bluetooth Device Class (`0x0c0000`):**
   - With no `CHASSIS` in `/etc/machine-info` and `#Class` commented out in `/etc/bluetooth/main.conf`, BlueZ advertised `Device Class: Miscellaneous` with PipeWire's `Rendering, Capturing` service bits (`0x0c0000`), causing Android to treat `orangepi-4a` solely as a Bluetooth audio device.
   - Setting `hostnamectl set-chassis desktop` and `Class = 0x000104` makes `hci0` advertise `Class: 0x7c0104` (`Computer, Desktop workstation`, `Service Classes: Rendering, Capturing, Object Transfer, Audio, Telephony`).

---

## Target Environment & Verified Build Metadata

| Item | Value |
| :--- | :--- |
| **Board / SoC** | Orange Pi 4A (`xunlong,orangepi-4a` / `allwinner,sun55i-t527`) |
| **Bluetooth Hardware** | Broadcom BCM4345C5 (`brcm,bcm4345c5`, UART1 serdev `hci_uart` + `btbcm`, `/lib/firmware/brcm/BCM4345C5.hcd`) |
| **OS** | Ubuntu 26.04 LTS (`AurealNix Kubuntu 0.4.1`), BlueZ `5.85-4ubuntu0.1`, BlueDevil `6.6.4` |
| **Kernel** | `6.18.44-g61025ec85b88` (`#81 SMP PREEMPT`, `aarch64`) |
| **Kernel Headers** | `/usr/src/linux-headers-6.18.44-g61025ec85b88` (full matching source tree + `Module.symvers`) |
| **Vermagic** | `6.18.44-g61025ec85b88 SMP preempt mod_unload aarch64` |

> **Note:** This suite supersedes and generalizes the earlier minimal `rfcomm` (no TTY) + `bnep` bundle under [`files_tools/droidcam-cli/bluetooth-kmod/`](../files_tools/droidcam-cli/bluetooth-kmod/). `install.sh` automatically removes any older duplicate copies from that directory if present.

---

## Directory Contents

```text
bluetooth_enable/
├── README.md
├── build.sh                     # Rebuild rfcomm.ko, bnep.ko, uhid.ko for running kernel
├── install.sh                   # Install .ko to extra/, depmod, autoload, Desktop class, obex drop-in, restart
├── uninstall.sh                 # Clean rollback of modules, autoload, obex drop-in, and main.conf backup
├── verify.sh                    # Live verification of lsmod, /proc/net/rfcomm, /dev/uhid, Class, OPP UUIDs, logs
├── prebuilt/                    # Furnished prebuilt artifacts for Linux 6.18.44-g61025ec85b88 (aarch64)
│   ├── rfcomm.ko                # Prebuilt RFCOMM (with TTY) module
│   ├── bnep.ko                  # Prebuilt BNEP (with multicast/protocol filters) module
│   ├── uhid.ko                  # Prebuilt UHID (/dev/uhid) module
│   ├── bluetooth-opi4a-6.18.44-aarch64.tar.gz  # One-file ready-to-install bundle (no compiler/headers needed)
│   └── SHA256SUMS               # Checksums for all prebuilt artifacts
├── config/
│   ├── bluetooth-opi4a.conf     # /etc/modules-load.d/bluetooth-opi4a.conf
│   └── obex-override.conf       # /etc/systemd/user/obex.service.d/override.conf (-P irmc,pbap)
└── kernel/
    ├── rfcomm/                  # Verbatim 6.18.44 core.c, sock.c, tty.c + Makefile (-DCONFIG_BT_RFCOMM_TTY=1) + rfcomm.ko
    ├── bnep/                    # Verbatim 6.18.44 core.c, sock.c, netdev.c, bnep.h + Makefile (MC/PROTO filters) + bnep.ko
    └── uhid/                    # Verbatim 6.18.44 uhid.c + Makefile + uhid.ko
```

---

## Quick Start

### Option A: One-file Prebuilt Artifact (no kernel headers or compiler needed)

Download [`prebuilt/bluetooth-opi4a-6.18.44-aarch64.tar.gz`](./prebuilt/bluetooth-opi4a-6.18.44-aarch64.tar.gz) (or individual `.ko` files under [`prebuilt/`](./prebuilt/)), verify with [`prebuilt/SHA256SUMS`](./prebuilt/SHA256SUMS), and install:

```bash
tar -xzf bluetooth-opi4a-6.18.44-aarch64.tar.gz
cd bluetooth-opi4a-6.18.44
sudo ./install.sh
./verify.sh
```

### Option B: From Repo / Rebuild from Source

### 1. (Optional) Rebuild from source for your running kernel

```bash
./build.sh
```

### 2. Install & activate (no reboot required)

```bash
sudo ./install.sh
```

### 3. Verify live host state

```bash
./verify.sh
```

Expected highlights:
- `lsmod` shows `rfcomm`, `bnep`, and `uhid` loaded
- `/proc/net/rfcomm` shows active listening RFCOMM sockets and `/dev/uhid` exists (`10, 239`)
- `hciconfig -a` reports `Class: 0x7c0104`, `Service Classes: Rendering, Capturing, Object Transfer, Audio, Telephony`, `Device Class: Computer, Desktop workstation`
- `bluetoothctl show` advertises `OBEX Object Push (00001105-...)`, `OBEX File Transfer (00001106-...)`, `Handsfree (0000111e-...)`, `Handsfree Audio Gateway (0000111f-...)`, and A2DP profiles
- `obex.service` is `active`, `kded6` `bluedevil` is loaded, and `journalctl -u bluetooth` shows zero errors

### 4. Refresh Android SDP Cache (if already paired)

Android / Samsung One UI caches the paired device's Class of Device and SDP service UUIDs at pairing time. If your phone still does not show `orangepi-4a` under **Share → Bluetooth**:
1. On the phone, **Unpair / Forget** `orangepi-4a`.
2. On the Orange Pi 4A, run `bluetoothctl remove <PHONE_MAC>`.
3. Pair again and mark the phone trusted (`bluetoothctl trust <PHONE_MAC>`).
4. Incoming files will be handled by KDE BlueDevil (and auto-accepted into `~/Downloads` if `~/.config/bluedevilreceiverrc` has `autoAccept=1`).

---

## Live Validation (2026-12-25)

Validated end-to-end on **Orange Pi 4A** (`6.18.44-g61025ec85b88`, Ubuntu 26.04 AurealNix Kubuntu 0.4.1, BlueZ 5.85, KDE BlueDevil 6.6.4) paired with **Samsung Galaxy S23 FE**:
- `rfcomm.ko` (TTY + socket), `bnep.ko` (protocol + multicast filters), and `uhid.ko` (`/dev/uhid`) loaded cleanly with zero `bluetoothd` or kernel errors.
- `hci0` advertises `Class: 0x7c0104` (`Computer, Desktop workstation` with `Object Transfer`) and UUIDs `00001105` (OBEX Object Push), `00001106` (OBEX File Transfer), `0000111e`/`0000111f` (Handsfree), and A2DP profiles.
- Bidirectional file transfers (`S23 FE → orangepi-4a` and `orangepi-4a → S23 FE`) and Bluetooth audio verified working.

---

## Prebuilt Artifacts & SHA-256 Checksums (`6.18.44-g61025ec85b88`)

Direct prebuilt artifacts are published under [`prebuilt/`](./prebuilt/) with [`prebuilt/SHA256SUMS`](./prebuilt/SHA256SUMS):

```text
8a5c1483c62cd264889d9a406e7ea87eeb6ac95981556d0a27a52de338dc3972  prebuilt/rfcomm.ko
411a5db7a3838e60cb5e8ba9586bc21a50c479281760c82e575a00a540ae71da  prebuilt/bnep.ko
81abc709de5a03926657de9d0a8ab52d1e498dbbf6f826b6a390ba4d2b2deb45  prebuilt/uhid.ko
```

(The bundle checksum for `prebuilt/bluetooth-opi4a-6.18.44-aarch64.tar.gz` is recorded in [`prebuilt/SHA256SUMS`](./prebuilt/SHA256SUMS).)

---

## Rollback

```bash
sudo ./uninstall.sh
```
