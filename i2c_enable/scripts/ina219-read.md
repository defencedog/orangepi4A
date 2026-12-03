# `ina219-read.sh` — Architecture, Measurements & Calculations Guide

`ina219-read.sh` is a lightweight, zero-dependency Bash script that reads live voltage, current, power, and shunt telemetry from the **native Linux kernel `ina2xx` `hwmon` driver** (`/sys/class/hwmon/hwmon*`) — requiring **no `sudo`** and **no Python packages**.

---

## 1. What Is Measured Directly vs. What Is Calculated

The Texas Instruments **INA219** does not directly measure current or power with a Hall sensor; instead, it contains two precision ADCs plus an internal hardware math engine calibrated by the shunt resistor value (`R100` = `0.100 Ω` = `100,000 µΩ`).

| Stage | Quantity | Sysfs File (`hwmon`) | Units in Sysfs | Directly Measured or Calculated? |
| --- | --- | --- | --- | --- |
| **1. Hardware ADC** | **Shunt Voltage** ($V_{\text{shunt}}$) | `in0_input` | millivolts (`mV`) | **Directly measured** across `VIN+` and `VIN-` ($10\,\mu\text{V}$ LSB, $\pm 320\text{ mV}$ range) |
| **1. Hardware ADC** | **Bus Voltage** ($V_{\text{bus}}$) | `in1_input` | millivolts (`mV`) | **Directly measured** between `VIN-` and `GND` ($4\text{ mV}$ LSB, `0–26 V` range) |
| **2. INA219 + `ina2xx` Calibration** | **Shunt Resistance** ($R_{\text{shunt}}$) | `shunt_resistor` | micro-ohms (`µΩ`) | **Configured parameter** — `ina2xx` defaults to `10000 µΩ` (`0.01 Ω`); must be set to **`100000 µΩ`** (`0.100 Ω`) for the Robiz `R100` board |
| **2. INA219 + `ina2xx` Calibration** | **Current** ($I$) | `curr1_input` | milliamps (`mA`) | **Calculated** by INA219 internal register (using `shunt_resistor` calibration) via Ohm's Law: $I = \frac{V_{\text{shunt}}}{R_{\text{shunt}}}$ |
| **2. INA219 + `ina2xx` Calibration** | **Power** ($P$) | `power1_input` | microwatts (`µW`) | **Calculated** by INA219 internal register from Current × Bus Voltage: $P = V_{\text{bus}} \times I$ |
| **3. `ina219-read.sh` (`awk`)** | **Formatted Display** | stdout | `V`, `A` (`mA`), `W`, `mV`, `Ω` | **Unit scaling only** (`in1_input / 1000`, `curr1_input / 1000`, `power1_input / 1000000`, `shunt_resistor / 1000000`) |

> **Why `V × I` and `Power` can differ slightly on a single snapshot:**  
> Because `ina219-read.sh` reads `in1_input`, `curr1_input`, and `power1_input` sequentially from sysfs (a few hundred microseconds apart while the SBC's dynamic load changes), and because `in0_input` is rounded to integer millivolts (`1 mV` across `0.1 Ω` = `10 mA` quantization) while `curr1_input` uses the higher-resolution internal shunt register, instantaneous snapshots can differ by a few percent. Over steady load, $P \approx V_{\text{bus}} \times I$ agrees closely.

---

## 2. How `ina219-read.sh` Works Internally

1. **Dynamic `hwmon` Discovery:** Scans `/sys/class/hwmon/hwmon*/name` for `ina219` so it works regardless of which `hwmonN` index Linux assigns (e.g., `hwmon5`).
2. **Unprivileged Sysfs Reads:** Reads `in1_input`, `curr1_input`, `power1_input`, `in0_input`, and `shunt_resistor` directly (`0444`/`0644` permissions — no `sudo` needed).
3. **Formatting via `awk`:** Converts raw integer sysfs values into clean decimal `V`, `A`, `W`, `mV`, and `Ω` without needing `bc` or Python.
4. **Signal-Safe Loop:** Traps `INT`/`TERM` (`Ctrl+C`) using `sleep "$INTERVAL" & wait $!` so termination is instantaneous.

---

## 3. Usage & Examples

```bash
# Single snapshot (human-readable)
./ina219-read.sh --once
# or
./ina219-read.sh -1

# Live monitoring (default 1s interval)
./ina219-read.sh

# Live monitoring with custom interval (e.g. 2s)
./ina219-read.sh 2

# CSV output for logging/plotting (timestamp,bus_v,curr_a,power_w,shunt_mv)
./ina219-read.sh --csv --once
./ina219-read.sh --csv 1 > power_log.csv
```

### Sample Live Output
```text
[2026-12-04 01:38:00] Bus: 19.808 V | Curr:  0.214 A ( 214 mA) | Power:  4.204 W | Shunt:  25 mV (R=0.100 Ohm)
```
