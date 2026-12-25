# Bluetooth HFP/HSP + PAN kernel modules for the Orange Pi 4A

> **Superseded by [`bluetooth_enable/`](../../../bluetooth_enable):** For a full standalone Bluetooth suite on Linux `6.18.44` — including `rfcomm.ko` **with TTY**, `bnep.ko` with multicast/protocol filters, `uhid.ko` (BLE HID), the BlueZ 5.85 `obex.service` OPP fix, and Desktop Computer Device Class — see [`bluetooth_enable/`](../../../bluetooth_enable).

Two out-of-tree kernel modules, **`rfcomm.ko`** and **`bnep.ko`**, that add the
Bluetooth profiles missing from the stock Orange Pi 4A kernel:

| Module | Config option | Restores |
|--------|---------------|----------|
| `rfcomm` | `CONFIG_BT_RFCOMM` | RFCOMM sockets → **HFP/HSP (Hands-Free / Headset)**, so a phone can send its microphone audio to this host over Bluetooth SCO. Also re-enables OBEX, PBAP, MAP, etc. |
| `bnep` | `CONFIG_BT_BNEP` | BNEP Ethernet emulation → **Bluetooth PAN / tethering** (`bnep0`). |

## Why this is needed

The running kernel was built with these options **disabled**:

```
$ grep -E 'CONFIG_BT_RFCOMM|CONFIG_BT_BNEP' /boot/config-$(uname -r)
# CONFIG_BT_RFCOMM is not set
# CONFIG_BT_BNEP is not set
```

As a result `bluetoothd` cannot start its Hands-Free service at boot:

```
bluetoothd[...]: profiles/network/bnep.c:bnep_init() kernel lacks bnep-protocol support
bluetoothd[...]: src/profile.c:ext_start_servers() RFCOMM server failed for Hands-Free unit:
                 socket(STREAM, RFCOMM): Protocol not supported (93)
```

Without RFCOMM there is no HFP/HSP control channel, so **no Bluetooth microphone
source can ever appear** — regardless of what the phone app ("Bluetooth Link" in
DroidCam) tries to do. `rfcomm.ko` fixes exactly that.

## Contents

```
bluetooth-kmod/
├── README.md
├── build.sh                 # rebuild both modules for the running kernel
├── install.sh               # install .ko + depmod + load at boot + restart BlueZ
├── rfcomm/
│   ├── Makefile
│   ├── core.c               # verbatim from kernel 6.18.44 net/bluetooth/rfcomm/
│   ├── sock.c
│   └── rfcomm.ko            # prebuilt, exact vermagic
└── bnep/
    ├── Makefile
    ├── core.c               # verbatim from kernel 6.18.44 net/bluetooth/bnep/
    ├── sock.c
    ├── netdev.c
    ├── bnep.h
    └── bnep.ko              # prebuilt, exact vermagic
```

The `.c`/`.h` sources are **unmodified upstream files**, copied from the kernel
source tree that ships as the installed headers package:

```
/usr/src/linux-headers-$(uname -r)/net/bluetooth/{rfcomm,bnep}/
```

Because that headers package is a *complete* matching kernel source tree (it even
contains `Module.symvers`), the modules build out-of-tree and get the exact
vermagic of the running kernel.

## Built for this host (kernel / OS)

| Item | Value |
| :--- | :--- |
| Hardware | Orange Pi 4A (Allwinner T527) |
| OS | **Ubuntu 26.04 LTS (Resolute Raccoon)** — `AurealNix Kubuntu 0.4.1` Orange Pi 4A image |
| Kernel | **`6.18.44-g61025ec85b88`** `#81 SMP PREEMPT Mon Aug 24 14:50:05 CEST 2026` |
| Architecture | `aarch64` / `arm64` |
| Kernel headers | `/usr/src/linux-headers-6.18.44-g61025ec85b88` |
| Build date | 2026-12-08 |

```
kernel:   Linux 6.18.44-g61025ec85b88  (aarch64, Ubuntu 26.04)
CONFIG_MODVERSIONS   not set    -> no symbol CRC matching required
CONFIG_MODULE_SIG    not set    -> no module signing required
CONFIG_CRC16=y, CONFIG_CRC32=y  -> RFCOMM/BNEP dependencies already built-in
```

Built artifacts:

```
vermagic: 6.18.44-g61025ec85b88 SMP preempt mod_unload aarch64
depends:  bluetooth
```

## Build

```bash
./build.sh          # needs the matching linux-headers package
```

## Install

```bash
sudo ./install.sh
```

The installer copies the modules into `/lib/modules/$(uname -r)/kernel/net/bluetooth/`,
runs `depmod`, adds `/etc/modules-load.d/droidcam-bluetooth.conf` so they load at
every boot, loads them immediately and restarts BlueZ.

## Verify

```bash
lsmod | grep -E '^(rfcomm|bnep)\b'
bluetoothctl show | grep -iE 'Handsfree|Headset'
```

A working host now advertises, alongside A2DP:

```
UUID: Handsfree                  (0000111e-0000-1000-8000-00805f9b34fb)
UUID: Handsfree Audio Gateway    (0000111f-0000-1000-8000-00805f9b34fb)
```

After a kernel upgrade the modules must be rebuilt for the new `uname -r`
(`./build.sh && sudo ./install.sh`).

## Notes / status

* Loading these modules is what makes the phone's DroidCam **"Bluetooth Link"**
  (Android `AudioManager.startBluetoothSco()` → HFP) possible at all. The DroidCam
  app code carries the symbols `bth_sco_link` and
  `android.media.ACTION_SCO_AUDIO_STATE_UPDATED`, confirming it uses HFP/SCO and
  **not** the classic WiFi `/v2/audio` Speex stream.
* `rfcomm.ko` is the module that matters for audio. `bnep.ko` is included for
  completeness (Bluetooth tethering / PAN).
* Exposing the received microphone as a PipeWire/PulseAudio capture source still
  depends on the audio stack selecting the `headset-head-unit` card profile for
  the paired phone; that part lives in userspace (WirePlumber/PipeWire), not in
  these modules.

## SHA-256

```
1018ae404e15805722591598c8104422b64defa538989c82df01075c59c08097  rfcomm/rfcomm.ko
c6dcf25655a55cde87c6bd985c10f05236d067dbcff469164ab0d8230f933eef  bnep/bnep.ko
```
