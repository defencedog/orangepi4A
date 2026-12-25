# Files, Tools & Prebuilt Packages for Orange Pi 4A (Ubuntu Jammy & Newer)

## 1. MediaFire FUSE & Shell Tools (`mediafire-fuse`)
Production FUSE filesystem driver and interactive shell for MediaFire cloud storage on ARM64 (`mediafire-tools_0.60+patched5_arm64.deb`).
- **Directory:** [`./mediafire-fuse/`](./mediafire-fuse/)
- **Features:** Complete aarch64 deb artifact, unified patch (`mediafire-fuse-0.60+patched5.patch`), patched source tree, and full documentation on mounting MediaFire storage (including support for `restic` backups).
- **Documentation:** See [`mediafire-fuse/README.md`](./mediafire-fuse/README.md).

---

## 2. Glide Hardware-Accelerated Media Player (`glide`)
Modern GStreamer + GTK4 + Rust media player featuring Cedar VPU hardware decoding for H.264, HEVC / H.265, and VP9.
- **Directory:** [`./glide/`](./glide/)
- **Features:** Prebuilt aarch64 deb package (`glide_0.6.9_arm64.deb`), real-time VPU telemetry support in `opi-mon`, and patch resolving Wayland window-sizing behavior (`glide_bug/`).
- **Documentation:** See [`glide/README.md`](./glide/README.md) and [`glide/GLIDE-VPU.md`](./glide/GLIDE-VPU.md).

---

## 3. Flow-Desktop YouTube Player with Clapper VPU Integration (`flow`)
Privacy-first desktop client for YouTube (Tauri 2 + React) patched to delegate video playback to Clapper for Cedar VPU hardware acceleration (`Flow_0.1.0-beta3_arm64.deb`).
- **Directory:** [`./flow/`](./flow/)
- **Features:** Prebuilt arm64 deb, Rust Tauri backend patch (`patch-flow-clapper.py`), React settings schema, and test automation scripts.
- **Documentation:** See [`flow/README.md`](./flow/README.md) and [`flow/FLOW-VPU-CLAPPER-INTEGRATION.md`](./flow/FLOW-VPU-CLAPPER-INTEGRATION.md).

---

## 4. FreeTube YouTube Player with Clapper VPU Integration (`freetube`)
Feature-rich, private desktop YouTube player (Electron 44 / ARM64) configured to launch Clapper for Cedar hardware VPU decoding (`freetube_0.26.0_beta_arm64.deb`).
- **Directory:** [`./freetube/`](./freetube/)
- **Features:** Prebuilt arm64 deb package, single-representation DASH stream optimization scripts (`clapper_yt_dlp_dash.py`, `clapper_yt_dlp_overrides.py`), and setup guide.
- **Documentation:** See [`freetube/README.md`](./freetube/README.md) and [`freetube/freetube-patch.md`](./freetube/freetube-patch.md).

---

## 5. Restic MediaFire Cloud Backup Suite (`restic`)
Automated, client-side encrypted, deduplicated cloud backup suite using `restic` to backup local directories directly to MediaFire cloud storage mounted via `mediafire-fuse` at `/media/mediafire/backup`.
- **Directory:** [`./restic/`](./restic/)
- **Features:** Automated mount-aware backup script (`restic-mediafire-backup.sh`), integrity verification (`--verify-data`), retention policy & pruning (`--prune`), and full restore instructions.
- **Engine Support:** Uses standard `restic` from Ubuntu default repos (`sudo apt install restic`), with full drop-in compatibility for `rustic-rs`.
- **Documentation:** See [`restic/README.md`](./restic/README.md).

---

## 6. SQLiteStudio for ARM64 (`SQLiteStudio-3.4.17`)
Desktop database manager for SQLite on Ubuntu ARM64:
- Main repository: [john-black-3k/sqlitestudio-linux-arm64](https://github.com/john-black-3k/sqlitestudio-linux-arm64)

### Extraction & Installation
```bash
# Extract multi-volume 7z archive
7z x SQLiteStudio-3.4.17.7z.001

# Install runtime dependencies
sudo apt install -y libsqlite3-dev libxcb-cursor0

# Configure desktop launcher
# Edit sqlitestudio.desktop with appropriate path, then:
gio launch sqlitestudio.desktop # verify it runs
sudo cp sqlitestudio.desktop /usr/local/share/applications/
```

---

## 7. Google Drive FUSE Mount (`google-drive-ocamlfuse`)

Mounts Google Drive as `/media/gdrive` on Ubuntu 26.04 / arm64 using a prebuilt `google-drive-ocamlfuse` 0.9.0 package. Includes OAuth Desktop-client setup, first login with Falkon, read/write verification, unmount/remount commands, and credential-safety notes.

- **Directory:** [`./google-drive-ocamlfuse/`](./google-drive-ocamlfuse/)
- **Package:** `google-drive-ocamlfuse_0.9.0-1ubuntu1_arm64.deb`
- **Requirements:** Ubuntu 26.04 / `libfuse3-4` / `fuse3`
- **Documentation:** See [`google-drive-ocamlfuse/README.md`](./google-drive-ocamlfuse/README.md).

---

## 8. Patched FreeRDP 3.31.0 Wayland Client (`freerdp-3.31.0-pr14177`)

Native Wayland `wlfreerdp` with the clipboard-dispatch fix from FreeRDP PR #14177 backported to 3.31.0. Fixes the libwayland 1.24 clipboard race that could abort the client during RDP sessions while preserving native Wayland clipboard support.

- **Directory:** [`./freerdp-3.31.0-pr14177/`](./freerdp-3.31.0-pr14177/)
- **Artifact:** `freerdp-3.31.0-pr14177-aarch64.7z` (self-contained aarch64 client and libraries)
- **Patches:** Upstream PR patch and the exact applied 3.31.0 backport
- **Requirements:** aarch64 / Wayland / Ubuntu 26.04 (tested on kernel 6.18.44)
- **Documentation:** See [`freerdp-3.31.0-pr14177/README.md`](./freerdp-3.31.0-pr14177/README.md).

---

## 9. Bennu File Manager (`bennu_0.6.2.rc.7-3_arm64.deb`)

Multi-column Linux desktop file manager written in Rust and Iced with built-in previews (text, Markdown, archives, PDF, Office, images, audio, and video) and virtualized large-directory views.

- **Package:** [`./bennu_0.6.2.rc.7-3_arm64.deb`](./bennu_0.6.2.rc.7-3_arm64.deb) (`0.6.2~rc.7-3`, `arm64`)
- **Install:** `sudo apt install ./bennu_0.6.2.rc.7-3_arm64.deb`

---

## 10. PaintFE Raster Image Editor (`paintfe_1.5.11-1_arm64.deb`)

GPU-accelerated lightweight raster image editor with layers, brushes, filters, selections, color adjustments, animation, Rhai scripting, and bundled Paint.NET compatibility host ([kylejckson/PaintFE](https://github.com/kylejckson/PaintFE)).

- **Package:** [`./paintfe_1.5.11-1_arm64.deb`](./paintfe_1.5.11-1_arm64.deb) (`1.5.11-1`, `arm64`)
- **Install:** `sudo apt install ./paintfe_1.5.11-1_arm64.deb`

---

## 11. Pinta Image Editor (`pinta_3.2~git20261224+d879b18-1_arm64.deb`)

Open-source drawing and image editing application built for ARM64 (`3.2` snapshot with GTK 4.8 and libadwaita 1.2 backport).

- **Package:** [`./pinta_3.2~git20261224+d879b18-1_arm64.deb`](./pinta_3.2~git20261224+d879b18-1_arm64.deb) (`3.2~git20261224+d879b18-1`, `arm64`)
- **Install:** `sudo apt install ./pinta_3.2~git20261224+d879b18-1_arm64.deb`
