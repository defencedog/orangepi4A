# droidcam-cli 2.2.0 on the Orange Pi 4A — phone camera + microphone over Wi-Fi

| | |
| :--- | :--- |
| **Package** | `droidcam-cli_2.2.0-1_arm64.deb` |
| **Target** | Ubuntu 26.04 LTS / Orange Pi 4A (Allwinner T527) / aarch64 |
| **Upstream** | [dev47apps/droidcam-linux-client](https://github.com/dev47apps/droidcam-linux-client) |
| **Upstream tag** | `v2.2.0` (commit `f0bb3de08203a409f05792c1ef3fa04701da81dd`) |
| **License** | GPL-2.0 |
| **Package SHA-256** | `efd790a587a7e3f73f48509165048085f0208c3e8df45717667d41c5d69a9b25` |

DroidCam turns an Android phone into a webcam **and a microphone** on this host.
This folder provides the command-line client and the small host-side glue used
here:

- **Video**: the client decodes the phone camera and writes it to a
  **v4l2loopback** device (`/dev/video5`), which browsers, meeting apps and
  players use as a normal webcam.
- **Microphone**: with `-a`, the client writes the phone microphone into the
  **ALSA loopback** card. A small bridge then exposes it on **PipeWire** as a
  microphone literally named **`DroidCam`**, selectable in any app or browser.

The phone side is the **classic DroidCam app** (bundled APK). It is the app that
answers the audio request this client makes.

---

## 1. Tested environment

| Item | Value |
| :--- | :--- |
| Hardware | Orange Pi 4A (Allwinner T527) |
| OS | **Ubuntu 26.04 LTS (Resolute Raccoon)** — `AurealNix Kubuntu 0.4.1` Orange Pi 4A image |
| Kernel | **`6.18.44-g61025ec85b88`** `#81 SMP PREEMPT Mon Aug 24 14:50:05 CEST 2026` |
| Architecture | `aarch64` / `arm64` |
| glibc | 2.43 (binary needs at most `GLIBC_2.38`) |
| Package | `droidcam-cli 2.2.0-1` |
| PipeWire / WirePlumber | PipeWire `1.6.2`, WirePlumber `0.5.13` |
| PulseAudio tools | `pulseaudio-utils 1:17.0` (`pactl`, `parec`, `pacat`) |
| FFmpeg | `7:8.0.1` |
| ALSA utils | `1.2.15.2` (`arecord`, `aplay`) |
| `snd-aloop` | `index=2`, 8 substreams |
| `v4l2loopback` | `/dev/video5`, label `DroidCam`, `exclusive_caps=1` |
| Phone endpoint | `192.168.1.76:4747` (Wi-Fi, DHCP — can change, e.g. `192.168.1.78`) |
| Test date | 2026-12-08 |

### Verified end-to-end on this host (2026-12-08)

| Check | Result |
| :--- | :--- |
| Package installs with `apt` | yes |
| `/dev/video5` (v4l2loopback, label `DroidCam`) | created, `root:video 0660` |
| Video over Wi-Fi | yes — 640×480, 25 fps, captured to MP4 |
| Microphone over Wi-Fi | yes — 16 kHz mono, real audio recorded end-to-end |
| PipeWire source | `droidcam_mic`, description **`DroidCam`**, 100% volume |
| Audio + video sample | 10 s MP4 with H.264 video + AAC audio, no silent gaps |

---

## 2. What is in this folder

| File | Purpose |
| :--- | :--- |
| `droidcam-cli_2.2.0-1_arm64.deb` | Prebuilt aarch64 package |
| `droidcam-cli_2.2.0-1_arm64.deb.sha256` | Package checksum |
| `DroidCam_Webcam_Classic_6.28_APKPure.apk` | **Phone app** — classic DroidCam (`com.dev47apps.droidcam`, v6.28/112), the variant that supports the microphone stream |
| `DroidCam_Webcam_Classic_6.28_APKPure.apk.sha256` | APK checksum |
| `droidcam-mic.sh` | ALSA loopback → PipeWire `DroidCam` microphone bridge |
| `droidcam-mic.service` | systemd **user** unit that runs the bridge (started on demand) |
| `droidcam-start` | One-command launcher: asks for the phone IP, starts the client, then the mic bridge |
| `51-droidcam-aloop.conf` | WirePlumber rule that keeps PipeWire off the loopback card |
| `bluetooth-kmod/` | *Optional / not used in this setup* — out-of-tree `rfcomm.ko` + `bnep.ko` for Bluetooth HFP/PAN. See its own README. |
| `README.md` | This guide |

Verify the package and APK:

```bash
cd files_tools/droidcam-cli
sha256sum -c droidcam-cli_2.2.0-1_arm64.deb.sha256
sha256sum -c DroidCam_Webcam_Classic_6.28_APKPure.apk.sha256
```

---

## 3. Install `droidcam-cli`

```bash
sudo apt-get install -s ./droidcam-cli_2.2.0-1_arm64.deb   # simulate first
sudo apt update
sudo apt install ./droidcam-cli_2.2.0-1_arm64.deb
```

Runtime dependencies (Ubuntu 26.04 names): `libasound2t64`, `libc6 (>= 2.38)`,
`libspeex1`, `libswscale9`, `libturbojpeg0`, `libusbmuxd-2.0-7`.

Verify:

```bash
command -v droidcam-cli
dpkg-query -W -f='${Package} ${Version} ${Architecture}\n' droidcam-cli
ldd "$(command -v droidcam-cli)" | grep 'not found' || echo "no missing libraries"
droidcam-cli    # prints usage and exits
```

Remove with `sudo apt remove droidcam-cli`.

---

## 4. Video — `v4l2loopback` → `/dev/video5`

### 4.1 Install the module

```bash
sudo apt update
sudo apt install v4l2loopback-dkms v4l2loopback-utils v4l-utils
dkms status | grep v4l2loopback
```

DKMS needs the matching kernel headers
(`/usr/src/linux-headers-$(uname -r)`):

```bash
sudo apt install "linux-headers-$(uname -r)"
sudo dpkg --configure -a
```

### 4.2 Load it

```bash
sudo modprobe v4l2loopback exclusive_caps=1 video_nr=5 card_label="DroidCam"
ls -l /dev/video5
cat /sys/class/video4linux/video5/name    # DroidCam
v4l2-ctl -d /dev/video5 --info            # Driver name: v4l2 loopback
```

The device is `root:video 0660`. Add your user to the `video` group if needed,
then log out and back in:

```bash
id -nG | grep -qw video || sudo usermod -aG video "$USER"
```

### 4.3 Load at boot (already configured on this host)

| File | Contents |
| :--- | :--- |
| `/etc/modprobe.d/v4l2loopback.conf` | `options v4l2loopback exclusive_caps=1 video_nr=5 card_label="DroidCam"` |
| `/etc/modules-load.d/v4l2loopback.conf` | `v4l2loopback` |

Apply without rebooting:

```bash
sudo systemctl restart systemd-modules-load
```

> The Orange Pi may expose other `/dev/videoN` nodes (ISP, codec, camera). Always
> address the loopback device explicitly with `-d /dev/video5`.

---

## 5. Microphone — `snd-aloop` + PipeWire source **`DroidCam`**

### 5.1 How the audio path works

```text
phone mic ──Wi-Fi──► droidcam-cli -a ──► ALSA loopback playback  hw:2,0,0
                                                   │  (paired by snd-aloop)
                                                   ▼
                        ALSA loopback capture   hw:2,1,0
                                                   │  arecord
                                                   ▼
                         PipeWire null sink  droidcam_sink (16 kHz mono)
                                                   │  monitor
                                                   ▼
                         PipeWire source  droidcam_mic  = "DroidCam"
                                                   │
                                                   ▼
                              Zoom / browser / any recording app
```

Key facts:

- The client writes **16 kHz mono S16** to `hw:2,0,0`.
- ALSA loopback pairs playback substream *i* of device 0 with capture substream
  *i* of device 1, so the matching capture is **`hw:2,1,0`**.
- **PipeWire must not open the loopback card.** If it does, the client fails
  with `snd_pcm_open(hw:2,0,0) failed: Device or resource busy` and the audio
  drops out. Sections 5.3 and 5.4 prevent this.

### 5.2 Load `snd-aloop` at boot (already configured on this host)

| File | Contents |
| :--- | :--- |
| `/etc/modules-load.d/droidcam-snd-aloop.conf` | `snd-aloop` |
| `/etc/modprobe.d/droidcam-snd-aloop.conf` | `options snd-aloop index=2` |

```bash
sudo systemctl restart systemd-modules-load
cat /proc/asound/cards        # "Loopback" at index 2
```

Without the module, `droidcam-cli -a` prints
`Audio loopback device not found. Is snd_aloop loaded?`.

### 5.3 Keep PipeWire off the loopback card (persistent)

Install the WirePlumber rule shipped in this folder:

```bash
mkdir -p ~/.config/wireplumber/wireplumber.conf.d
cp 51-droidcam-aloop.conf ~/.config/wireplumber/wireplumber.conf.d/
systemctl --user restart wireplumber
```

The rule disables `alsa_card.platform-snd_aloop.0` in PipeWire/WirePlumber. The
raw ALSA devices `hw:2,0,0` and `hw:2,1,0` stay available to `droidcam-cli` and
`arecord`.

Verify the card is no longer managed by PipeWire:

```bash
pactl list short cards | grep snd_aloop || echo "loopback card released (good)"
```

Quick one-off alternative without the rule:

```bash
pactl set-card-profile alsa_card.platform-snd_aloop.0 off
```

### 5.4 Install the `DroidCam` microphone (started on demand)

The bridge script reads `hw:2,1,0` and feeds the PipeWire source. Install it as a
**user** service, but do **not** enable it at boot — `droidcam-start` (section
6.0) starts it when you need it and stops it when you quit, so the bridge is not
resident in memory the rest of the time:

```bash
install -m 755 droidcam-mic.sh ~/.local/bin/droidcam-mic.sh
install -m 755 droidcam-start  ~/.local/bin/droidcam-start
mkdir -p ~/.config/systemd/user
cp droidcam-mic.service ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user disable --now droidcam-mic.service   # keep it OUT of boot
```

The unit runs `~/.local/bin/droidcam-mic.sh`, restarts on failure, and waits for
PipeWire. It is safe to start before `droidcam-cli`; when no client is sending
audio the source is simply silent.

> Run the service by hand only if you already run the client yourself:
>
> ```bash
> systemctl --user start droidcam-mic.service
> ```

Verify (while `droidcam-start` is running):

```bash
systemctl --user status droidcam-mic.service
pactl list short sinks   | grep droidcam
pactl list short sources | grep droidcam
pactl list sources | grep -A6 'Name: droidcam_mic' | grep -E 'Description|Sample'
# Description: DroidCam
```

Live logs:

```bash
journalctl --user -u droidcam-mic -f
```

> Prefer the mic always available, even without the launcher? Then enable it at
> boot instead — at the cost of the bridge always using memory:
>
> ```bash
> systemctl --user enable --now droidcam-mic.service
> loginctl enable-linger "$USER"   # start headless, without a graphical login
> ```

### 5.5 Select `DroidCam` in apps and browsers

Start the client with audio (section 6), then pick **DroidCam** as the input:

- **pavucontrol** → *Input Devices* → select `DroidCam` (its VU meter moves with
  the phone).
- **Browser** (e.g. Google Meet): microphone list → `DroidCam`.
- **Default source** (optional):

  ```bash
  pactl set-default-source droidcam_mic
  ```

To go back to the built-in codec mic:

```bash
pactl set-default-source alsa_input.platform-7110000.codec.stereo-fallback
```

### 5.6 Phone app (required for audio)

Install the bundled **classic DroidCam** app and grant it the **Microphone**
permission:

```text
DroidCam_Webcam_Classic_6.28_APKPure.apk
package   com.dev47apps.droidcam
version   6.28 (versionCode 112)
sha256    c43430bcb513104f7310a9453d5cd6069eafd677bda55885422b5dea8d6f9eda
```

The app displays the IP address and port to pass to the client.

### 5.7 Manual audio test

With `droidcam-start` running, the service holds `hw:2,1,0`, so test the
**PipeWire source** directly (no need to stop anything):

```bash
parec --device=droidcam_mic --rate=16000 --channels=1 --format=s16le > /tmp/mic.raw
ffmpeg -f s16le -ar 16000 -ac 1 -i /tmp/mic.raw /tmp/mic.wav
aplay /tmp/mic.wav        # you should hear the phone microphone
```

To test the raw ALSA loopback instead, stop the service first (it owns the
capture device):

```bash
systemctl --user stop droidcam-mic
arecord -D hw:2,1,0 -f S16_LE -r 16000 -c 1 -d 5 /tmp/raw.wav
aplay /tmp/raw.wav
systemctl --user start droidcam-mic
```

---

## 6. Usage

The app shows the connection data. Pass the IP and port as two positional
arguments.

### 6.0 One command: `droidcam-start` (recommended)

`droidcam-start` prompts for the phone IP, starts `droidcam-cli` **first**, then
starts `droidcam-mic.service`, and stops both when you press Ctrl-C:

```bash
droidcam-start
# DroidCam phone IP [192.168.1.78]: <Enter>
```

It remembers the last IP in `~/.config/droidcam/phone-ip` and offers it as the
default. Because the mic unit is **not** enabled at boot, it only uses memory
while the launcher is running. If a `droidcam-cli` is already connected (the
classic app allows one client), the launcher asks before overriding it.

The rest of this section documents the manual pieces it wraps, for when you want
to run the client yourself.

### 6.1 Wi-Fi (this setup)

```bash
PHONE=192.168.1.76     # IP shown in the app (DHCP-assigned — re-check if it fails)
droidcam-cli -a -v -nocontrols -dev=/dev/video5 "$PHONE" 4747
```

- `-a` enables audio (loopback → PipeWire `DroidCam`).
- `-v` is the default; kept explicit here.
- `-nocontrols` disables the interactive stdin console (use it under a service or
  when you do not need the `?` menu).
- `-dev=/dev/video5` selects the loopback video device.

### 6.2 USB / ADB (Android)

```bash
droidcam-cli adb 4747
ANDROID_SERIAL=<serial> droidcam-cli adb 4747
```

### 6.3 iOS

```bash
droidcam-cli ios 4747
```

### 6.4 Listen mode

Video only, waits for a connection:

```bash
droidcam-cli -l 4747
```

### 6.5 Options

| Option | Meaning |
| :--- | :--- |
| `-v` | Enable video (default) |
| `-a` | Enable audio (needs `snd-aloop`; see section 5) |
| `-vflip` / `-hflip` | Flip vertically / horizontally |
| `-nocontrols` | Do not read interactive commands from stdin |
| `-dev=PATH` | Use a specific v4l2loopback device, e.g. `-dev=/dev/video5` |
| `-size=WxH` | Video size, e.g. `640x480`, `1280x720`, `1920x1080` |

### 6.6 Record a 10-second video + audio sample (optional)

**ffmpeg one-liner.** Requires `droidcam-cli` connected (its video is written to
`/dev/video5`) and the `droidcam-mic` service running (audio comes from the
`DroidCam` PipeWire source):

```bash
ffmpeg -y -f pulse -i droidcam_mic \
  -f v4l2 -i /dev/video5 \
  -t 10 -c:v libx264 -preset veryfast -pix_fmt yuv420p \
  -c:a aac -b:a 128k ~/droidcam-sample-10s.mp4
```

Inspect the result:

```bash
ffprobe -hide_banner ~/droidcam-sample-10s.mp4
```

> - Read video from the client's virtual camera **`/dev/video5`**, **not** from
>   the phone's `http://<phone>:4747/video` MJPEG URL. The classic DroidCam app
>   is **single-client**: while `droidcam-cli` is connected, the phone answers
>   any second client with *"DroidCam is connected to another client"* (an HTML
>   page), which `ffmpeg` reports as `Invalid data found when processing input`.
>   Reading `/dev/video5` avoids that and works alongside the running client.
> - Keep the phone microphone **unmuted** and the client connected. If the first
>   moments come out silent the source was idle — simply record again.
> - If `-f pulse` input is not available in your `ffmpeg` build, use the two-step
>   fallback below, which records the source with `parec` and then muxes.

Fallback (two steps):

```bash
timeout 11 parec --device=droidcam_mic --rate=16000 --channels=1 --format=s16le > /tmp/aud10.raw &
ffmpeg -y -hide_banner -f v4l2 -i /dev/video5 -t 10 \
  -c:v libx264 -preset veryfast -pix_fmt yuv420p /tmp/vid10.mp4
wait
ffmpeg -y -hide_banner -i /tmp/vid10.mp4 \
  -f s16le -ar 16000 -ac 1 -i /tmp/aud10.raw \
  -c:v copy -c:a aac -b:a 128k -shortest /tmp/droidcam-sample-10s.mp4
ffprobe -hide_banner /tmp/droidcam-sample-10s.mp4
```

---

## 7. Troubleshooting

### 7.0 Quick end-to-end test in a browser

Open **<https://webcam.org/test/>** in a browser **on the Orange Pi** (HTTPS is
required by the browser). Click *Start camera test*:

- **Camera list** should contain the DroidCam camera (`/dev/video5`). Start the
  client first, otherwise the device has no frames.
- **Microphone list** should contain **`DroidCam`**.
- The **mic level meter** should move when you talk near the phone.

This page runs entirely locally in the browser, so it is a fast way to prove the
whole host pipeline (video device + PipeWire source) without involving a meeting
app.

### 7.1 `No v4l2loopback device found` / no picture

```bash
sudo modprobe v4l2loopback exclusive_caps=1 video_nr=5 card_label="DroidCam"
ls -l /dev/video5
droidcam-cli -dev=/dev/video5 <ip> <port>
```

Some viewers only show the device once the client is streaming. If `video_nr=5`
is taken, choose another number and use the matching `-dev=`.

### 7.2 Cannot connect over Wi-Fi

```bash
ping -c 2 <phone-ip>
ss -tn | grep 4747
```

The phone app is the server and only listens while it is running in the
foreground. Bring the app to the front and confirm the camera preview is active.
Also confirm the phone and the Orange Pi are on the same network and the router
does not have client isolation enabled.

### 7.3 Phone shows `Connection timeout … antivirus …`

This is a generic phone-app message meaning the PC side did not complete the
connection (the antivirus mention is Windows-oriented). It usually happens when
the client was stopped/killed, several probes connected and disconnected
rapidly, or Wi-Fi dropped. Reopen the app, then start **one** client and leave it
running:

```bash
droidcam-cli -a -v -nocontrols -dev=/dev/video5 <phone-ip> 4747
```

### 7.4 No microphone / silent audio — checklist

Work through these in order:

1. **Client started with `-a`** and the phone shows *Audio connected*.
2. **Classic app + microphone permission** — use the bundled classic APK
   (section 5.6) and allow the Microphone permission.
3. **`snd-aloop` loaded**:

   ```bash
   cat /proc/asound/cards | grep -i loopback
   ls -l /dev/snd/pcmC2D0p /dev/snd/pcmC2D1c
   ```

4. **PipeWire is not holding the card** (the usual cause of intermittent
   audio):

   ```bash
   pactl list short cards | grep snd_aloop && echo "RELEASE IT (section 5.3)"
   ```

   Apply `51-droidcam-aloop.conf` and restart WirePlumber.

5. **No `Device or resource busy`** in the client output. If present, something
   still owns `hw:2,0,0`; release the card (section 5.3).

6. **Bridge service is running**:

   ```bash
   systemctl --user status droidcam-mic.service
   journalctl --user -u droidcam-mic -n 30 --no-pager
   ```

7. **The source exists and is not muted**:

   ```bash
   pactl list sources | grep -A8 'Name: droidcam_mic'
   ```

8. **The source carries signal** (section 5.7). If `mic.wav` is silent, the
   problem is upstream (app, client, loopback), not the PipeWire source.

9. **App/browser picked the right input** — select `DroidCam`, not the built-in
   codec mic.

### 7.5 `Audio loopback device not found. Is snd_aloop loaded?`

```bash
sudo modprobe snd-aloop index=2
cat /proc/asound/cards
```

Then restart the bridge: `systemctl --user restart droidcam-mic`.

### 7.6 Audio works, then drops out / `Device or resource busy`

PipeWire grabbed the loopback card. Install the WirePlumber rule (section 5.3)
and restart WirePlumber. Device indices in `snd-aloop` do not change at runtime,
but a reboot that loads the card at a different index would change `hw:2,...`;
keep `index=2` in `/etc/modprobe.d/droidcam-snd-aloop.conf`.

### 7.7 `Error opening /dev/videoN` (permission denied)

```bash
sudo usermod -aG video "$USER"
```

Log out and back in afterwards.

### 7.8 `ffmpeg` cannot read `/dev/video5` (`Device or resource busy`)

`v4l2loopback` with `exclusive_caps=1` allows the client (producer) plus **one**
capture reader at a time, so `ffmpeg -f v4l2 -i /dev/video5` normally works
while `droidcam-cli` runs. You only get `Device or resource busy` when another
process already has the device open for capture — close that reader and retry.

> Do **not** fall back to the phone's `http://<phone-ip>:4747/video` MJPEG URL
> for a second stream: the classic app is single-client and answers with an HTML
> *"DroidCam is connected to another client"* page while `droidcam-cli` holds
> the connection.

### 7.9 `DroidCam` appears in the list but the meter never moves

- Is `droidcam-cli -a` actually running and connected?
- Does the phone show *Audio connected*?
- Check the bridge: `journalctl --user -u droidcam-mic -f` should show
  `bridging hw:2,1,0 -> droidcam_sink`.
- Verify raw ALSA audio (stop the service first, section 5.7). If `raw.wav` is
  silent, the phone/client side is the problem.

### 7.10 `ffmpeg`/`parec`: `Error opening input file droidcam_mic`

The source exists — libpulse simply cannot reach your user's PipeWire/Pulse
socket. This happens when the command runs without the user's runtime
environment: typically under `sudo`/root, `cron`, a system service, or a plain
SSH/non-login shell.

Check in the **same shell**:

```bash
echo "$XDG_RUNTIME_DIR"   # expect /run/user/1000
pactl info | head -1      # expect Socket: .../run/user/1000/pulse/native
```

Fix: run as your normal user (no `sudo`). If you must elevate or run from a
service/SSH, point libpulse at the socket:

```bash
sudo XDG_RUNTIME_DIR=/run/user/1000 PULSE_SERVER=unix:/run/user/1000/pulse/native \
  ffmpeg -f pulse -i droidcam_mic ...
```

> A wrong source **name** does not error — libpulse silently falls back to the
> default source — so this message is always an environment/connection problem,
> not a missing `droidcam_mic`.

---

## 8. Optional: Bluetooth (`bluetooth-kmod/`)

Not part of the Wi-Fi setup above. The stock kernel was built without
`CONFIG_BT_RFCOMM` / `CONFIG_BT_BNEP`; the [`bluetooth-kmod/`](./bluetooth-kmod)
folder contains `rfcomm.ko` + `bnep.ko` built for the exact running kernel to add
Bluetooth HFP/HSP and PAN. See its README for build, install and verification.

---

## 9. Package provenance

- Upstream: <https://github.com/dev47apps/droidcam-linux-client>
- Tag `v2.2.0`, commit `f0bb3de08203a409f05792c1ef3fa04701da81dd`
- Build target: `make droidcam-cli`
- Build host: Orange Pi 4A (Allwinner T527), Ubuntu 26.04 LTS, aarch64,
  kernel `6.18.44-g61025ec85b88`, glibc 2.43
- Build command: `make droidcam-cli USBMUXD="-lusbmuxd-2.0"`
  (Ubuntu 26.04 exports `libusbmuxd-2.0.pc`, not the older `libusbmuxd.pc`)
- Build dependencies: `build-essential`, `pkg-config`, `libavutil-dev`,
  `libswscale-dev`, `libasound2-dev`, `libspeex-dev`, `libusbmuxd-dev`,
  `libplist-dev`, `libturbojpeg0-dev`
- Linked libraries: `libswscale.so.9`, `libturbojpeg.so.0`,
  `libusbmuxd-2.0.so.7`, `libspeex.so.1`, `libasound.so.2`, `libc.so.6`
- Max required glibc symbol: `GLIBC_2.38`
- License: GPL-2.0

The package contains no credentials, tokens, account names, or host-specific
state. The GTK GUI client and any kernel module are not included.