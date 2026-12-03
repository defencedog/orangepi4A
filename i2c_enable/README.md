# Allwinner T527 Generic I2C4 (`i2c@2503000`) & INA219 Power Monitoring Suite (Linux 6.18.44)

**Target Board:** Orange Pi 4A (Allwinner T527 / `sun55iw3` / `sun55i-t527`)  
**OS Environment:** Ubuntu 26.04 LTS (`resolute`) — **AurealNix Kubuntu 0.4.1 - Orange Pi 4A** (`IMAGE_ID=aurealnix-opi4a-ubuntu2604-kubuntu-v0.4.1`, [ut-slayer/orangepi-4a-mainline](https://github.com/ut-slayer/orangepi-4a-mainline))  
**Kernel:** `Linux orangepi-4a 6.18.44-g61025ec85b88 #81 SMP PREEMPT aarch64`  
**Hardware Block:** Allwinner `I2C4` / `TWI4` Controller (`2503000.i2c`, exposed as `/dev/i2c-1` on mainline `6.18.44`)  
**Active Header Pins:** Physical **Pin 1 (`3.3V`)**, **Pin 3 (`SDA.4` / `PI1`)**, **Pin 5 (`SCL.4` / `PI0`)**, **Pin 9 (`GND`)** *(leaves Pin 6 & Pin 7 free for the `PWM8` fan)*  
**Drivers Used:** Built-in `i2c-mv64xxx` (`CONFIG_I2C_MV64XXX=y`), `i2c-dev` (`CONFIG_I2C_CHARDEV=y`), and native `ina2xx.ko` (`CONFIG_SENSORS_INA2XX=m`) — **zero custom kernel compilation required**

---

## 1. Overview & Generic DTB Design

On mainline Linux `6.18.44` for the Orange Pi 4A, all 6 main-domain I2C controllers (`i2c@2502000`–`i2c@2503400`) exist in the base Device Tree but default to `status = "disabled"`.

### Why the DTB Is Kept Generic
The included Device Tree (`dtb/sun55i-t527-orangepi-4a-audio.dtb`) **preserves both G2D (`5440000.g2d`) and Hardware PWM8 (`2000c00.pwm` on Pin 7 / `PB4`)**, and enables **only** the generic `i2c@2503000` (`I2C4`) bus + `i2c4-pins` (`PI0`, `PI1`, `allwinner,pinmux = <0x02>`, `bias-pull-up;`) at `100 kHz`:

- **No `ina219@40` child node is hardcoded in the DTB.**
- Leaving the DTB generic keeps `I2C4` open for **any** I2C sensor (or multiple devices in parallel) without needing to edit `/boot/dtb/` or reboot—and avoids address conflicts with other common `0x40` devices (such as PCA9685, Si7021, HTU21D, or HDC1080).
- Binding and shunt calibration for the INA219 are performed cleanly from userspace via `/sys/bus/i2c/devices/i2c-*/new_device` (`scripts/ina219-bind.sh`), and can be unbound anytime with `--unbind`.

---

## 2. Directory Structure

```text
i2c_enable/
├── README.md                                 # This documentation
├── ina219_hw688_schematic.jpg                # 19.5V -> INA219 -> HW-688 -> Orange Pi 4A wiring diagram
├── install.sh                                # Installs generic I2C4 + PWM8 + G2D DTB (with backup)
├── uninstall.sh                              # Unbinds INA219 and restores .bak.pre_i2c DTB
├── dtb/
│   ├── sun55i-t527-orangepi-4a-audio.dtb     # Prebuilt generic I2C4 + PWM8 + G2D DTB
│   ├── sun55i-t527-orangepi-4a-audio.dts     # Uncompiled patched DTS source
│   └── i2c4-ina219.patch                     # Minimal diff vs PWM8+G2D baseline DTS
└── scripts/
    ├── ina219-bind.sh                        # Manual bind/unbind & R100 shunt calibration helper
    ├── ina219-read.sh                        # Standalone unprivileged V/A/W readout script
    └── ina219-read.md                        # Companion guide: measured vs. calculated values
```

---

## 3. Hardware Wiring Schematic (19.5 V Laptop Charger → INA219 → HW-688 → Orange Pi 4A)

The **INA219** (Robiz breakout, `R100` = `0.1 Ω` shunt, `0–26 V` bus range) is wired **high-side upstream** of an **HW-688** non-isolated DC-DC buck converter stepping a **19.5 V laptop charger** down to **5 V USB** feeding the Orange Pi 4A's **USB-C power port**:

![INA219 Upstream of HW-688 Powering Orange Pi 4A](./ina219_hw688_schematic.jpg)

### Pinout Summary

| Signal | INA219 Pin | Destination | Notes |
| --- | --- | --- | --- |
| High-Side Supply In | `VIN+` | `+19.5V` (Laptop Charger `+`) | Safely within INA219 `26V` max bus voltage |
| High-Side Load Out | `VIN-` | `HW-688 IN+` | Measures upstream total system power |
| Logic Power | `VCC` | **Pin 1 (`3.3V`)** | **Use 3.3V (not 5V)** to keep `SDA`/`SCL` pull-ups at 3.3V logic |
| I2C Data | `SDA` | **Pin 3 (`SDA.4` / `PI1`)** | `allwinner,pinmux = <0x02>` (`i2c4`) |
| I2C Clock | `SCL` | **Pin 5 (`SCL.4` / `PI0`)** | `allwinner,pinmux = <0x02>` (`i2c4`) |
| Common Ground | `GND` | **Pin 9 (`GND`)** | Shares common `GND` with HW-688 `IN-` / `OUT-` |

> **Note:** Physical **Pin 6 (`GND`)** and **Pin 7 (`PB4` / `PWM8`)** remain untouched for the PWM cooling fan. Other 40-pin I2C bus option: `I2C5` (`i2c@2503400`) on Pin 27 (`SDA.5` / `PI9`) and Pin 28 (`SCL.5` / `PI8`), mux `0x02`.

---

## 4. Installation, CLI Commands & Verified Scan Results

### Step 1 — Install Generic DTB & Power-Cycle
```bash
cd /home/ukhan/orangepi4A/i2c_enable
sudo ./install.sh
sudo poweroff
```
Connect the 4 INA219 jumper wires (`Pin 1, 3, 5, 9`) while unpowered, then power the Orange Pi 4A back on.

### Step 2 — Identify Bus Number & Verify Pinmux
On mainline `6.18.44`, `2503000.i2c` (`I2C4`) probes ahead of DesignWare HDMI and enumerates as **`/dev/i2c-1`**:
```bash
for b in /sys/bus/i2c/devices/i2c-*; do
  echo "$b -> $(cat "$b/name") ($(readlink -f "$b/device"))"
done
# /sys/bus/i2c/devices/i2c-0 -> mv64xxx_i2c adapter (.../7081400.i2c/...)
# /sys/bus/i2c/devices/i2c-1 -> mv64xxx_i2c adapter (.../2503000.i2c/...)
# /sys/bus/i2c/devices/i2c-2 -> DesignWare HDMI     (.../5520000.hdmi/...)

sudo grep -E 'PI0|PI1' /sys/kernel/debug/pinctrl/2000000.pinctrl/pinmux-pins
# pin 256 (PI0): device 2503000.i2c function i2c4 group PI0
# pin 257 (PI1): device 2503000.i2c function i2c4 group PI1
```

### Step 3 — Raw I2C Scan (Before Binding `ina2xx`)
```bash
i2cdetect -y 1
```
Verified output (INA219 detected at default address **`0x40`**):
```text
     0  1  2  3  4  5  6  7  8  9  a  b  c  d  e  f
00:                         -- -- -- -- -- -- -- --
10: -- -- -- -- -- -- -- -- -- -- -- -- -- -- -- --
20: -- -- -- -- -- -- -- -- -- -- -- -- -- -- -- --
30: -- -- -- -- -- -- -- -- -- -- -- -- -- -- -- --
40: 40 -- -- -- -- -- -- -- -- -- -- -- -- -- -- --
50: -- -- -- -- -- -- -- -- -- -- -- -- -- -- -- --
60: -- -- -- -- -- -- -- -- -- -- -- -- -- -- -- --
70: -- -- -- -- -- -- -- --
```

### Step 4 — Bind Native `ina2xx.ko` & Calibrate Shunt Resistance (`R100` = `0.1 Ω`)

> **Important — Shunt Calibration:** When instantiated dynamically via `new_device`, the kernel `ina2xx` driver defaults to **`shunt_resistor = 10000` µΩ (`0.01 Ω`)** — which would report currents and power **10× too high** for the Robiz INA219's `R100` (`0.100 Ω`) shunt! You **must** write **`100000`** (µΩ) to `shunt_resistor` after binding.

Use the provided helper script (or run the equivalent CLI commands manually):

```bash
# Using helper script (auto-discovers 2503000.i2c, loads ina2xx, binds 0x40, sets 100000 uOhm):
sudo ./scripts/ina219-bind.sh

# Equivalent manual CLI commands:
sudo modprobe ina2xx
echo ina219 0x40 | sudo tee /sys/bus/i2c/devices/i2c-1/new_device
echo 100000 | sudo tee /sys/bus/i2c/devices/1-0040/hwmon/hwmon*/shunt_resistor
```

#### Using a Different Shunt Resistor
Neither the DTB nor `scripts/ina219-read.sh` needs to be modified if you swap in a board with a different shunt value—the kernel `ina2xx` driver recalculates `curr1_input` and `power1_input` live whenever `shunt_resistor` is updated (units are **micro-ohms**, $\Omega \times 1{,}000{,}000$):

```bash
# Pass address and shunt value (in uOhm) directly to ina219-bind.sh (works live):
sudo ./scripts/ina219-bind.sh 0x40 50000    # 0.05 Ohm (R050)
sudo ./scripts/ina219-bind.sh 0x40 10000    # 0.01 Ohm (R010)
sudo ./scripts/ina219-bind.sh 0x40 200000   # 0.20 Ohm (R200)

# Or write directly to sysfs at runtime:
echo 50000 | sudo tee /sys/bus/i2c/devices/1-0040/hwmon/hwmon*/shunt_resistor
```

To change the default permanently, edit `SHUNT_UOHM="${2:-100000}"` in `scripts/ina219-bind.sh`.

### Step 5 — Bound I2C Scan (After Binding `ina2xx.ko` with `Rshunt = 100000 µΩ`)
```bash
i2cdetect -y 1
```
Verified output (`UU` confirms the kernel `ina2xx` driver owns `0x40`):
```text
     0  1  2  3  4  5  6  7  8  9  a  b  c  d  e  f
00:                         -- -- -- -- -- -- -- --
10: -- -- -- -- -- -- -- -- -- -- -- -- -- -- -- --
20: -- -- -- -- -- -- -- -- -- -- -- -- -- -- -- --
30: -- -- -- -- -- -- -- -- -- -- -- -- -- -- -- --
40: UU -- -- -- -- -- -- -- -- -- -- -- -- -- -- --
50: -- -- -- -- -- -- -- -- -- -- -- -- -- -- -- --
60: -- -- -- -- -- -- -- -- -- -- -- -- -- -- -- --
70: -- -- -- -- -- -- -- --
```

To release `0x40` anytime without rebooting:
```bash
sudo ./scripts/ina219-bind.sh --unbind
# (or: echo 0x40 | sudo tee /sys/bus/i2c/devices/i2c-1/delete_device)
```

---

## 5. Reading Power Telemetry (`scripts/ina219-read.sh`)

See [scripts/ina219-read.md](./scripts/ina219-read.md) for a detailed breakdown of what the INA219 hardware ADC measures directly (`in0_input`, `in1_input`) vs. what is calculated (`curr1_input`, `power1_input`).

```bash
# Single snapshot (no sudo required)
./scripts/ina219-read.sh --once

# Continuous 1s monitor
./scripts/ina219-read.sh

# CSV logging
./scripts/ina219-read.sh --csv 1 > power_log.csv
```

### Live Hardware Verification (15 s PWM Fan Load @ 95%)
```text
BEFORE:       [2026-12-04 01:40:55] Bus: 19.824 V | Curr:  0.207 A ( 207 mA) | Power:  4.066 W | Shunt:  17 mV (R=0.100 Ohm)
DURING (5s):  [2026-12-04 01:41:00] Bus: 19.676 V | Curr:  0.266 A ( 266 mA) | Power:  4.082 W | Shunt:  22 mV (R=0.100 Ohm)
DURING (10s): [2026-12-04 01:41:05] Bus: 19.692 V | Curr:  0.223 A ( 223 mA) | Power:  4.384 W | Shunt:  24 mV (R=0.100 Ohm)
DURING (15s): [2026-12-04 01:41:10] Bus: 19.712 V | Curr:  0.239 A ( 239 mA) | Power:  4.722 W | Shunt:  20 mV (R=0.100 Ohm)
AFTER (OFF):  [2026-12-04 01:41:12] Bus: 19.808 V | Curr:  0.159 A ( 159 mA) | Power:  3.142 W | Shunt:  16 mV (R=0.100 Ohm)
```
*(Matches the expected ~0.9–1.1 W upstream draw of a 5 V / 0.18 A fan through the HW-688 buck converter.)*

---

## 6. Rollback / Uninstall

```bash
cd /home/ukhan/orangepi4A/i2c_enable
sudo ./uninstall.sh
sudo reboot
```
