# Patched FreeRDP 3.31.0 `wlfreerdp` — native Wayland clipboard fix (PR #14177)

Ready-to-use aarch64 build of the FreeRDP Wayland client with the
clipboard-dispatch fix from [FreeRDP PR #14177](https://github.com/FreeRDP/FreeRDP/pull/14177)
backported to FreeRDP 3.31.0.

The stock client could abort under libwayland 1.24 when clipboard sharing was
active. The usual workarounds were to disable file clipboard
(`-clipboard:files-to:off`) or switch to KRDC, but both remove the native
Wayland clipboard path. This artifact keeps the native client and applies the
upstream clipboard-thread fix instead.

- **Artifact:** `freerdp-3.31.0-pr14177-aarch64.7z`
- **Archive sha256:** `2b49983ffd5661bf2afe53b6170d6a04712af81f8065882e3502c02edf0f6ee2`
- **Archive size:** 1,819,991 bytes (1.8 MiB); about 9 MiB extracted
- **Base source:** FreeRDP tag `3.31.0`, commit `aa8650b300aa4cabd85d9c72b431301509b9043f`
- **PR head:** `d88c93e6b744041595c0d9f7b1a94e6abe00c0a8`
- **PR base (master):** `b7985f774c39bf8ac47c6ea5f08b65dc676c96e1`
- **Build date:** 2026-12-07
- **License:** Apache License 2.0 (FreeRDP); see [`LICENSE`](./LICENSE)

> PR #14177 is still open and is not part of a released distro package.
> `wlfreerdp` itself is marked deprecated upstream in favor of an SDL3 client.
> This artifact exists specifically to preserve the native Wayland clipboard
> path until the fix is merged and packaged.

---

## 1. The problem

The failure was observed with:

- Client: Orange Pi 4A, Ubuntu 26.04, kernel `6.18.44-g61025ec85b88`,
  Wayland session, libwayland 1.24.0, FreeRDP 3.31.0 `wlfreerdp`
- Server: Raspberry Pi 5, Debian 12 bookworm, xrdp `0.9.21.1`, XFCE

With clipboard sharing enabled, the Wayland client aborted during clipboard
activity. The xrdp server stayed healthy; its log only showed a delayed SSL EOF
after the client disappeared. That ruled out a server crash and pointed at the
client-side Wayland clipboard implementation.

The same behavior is tracked upstream as FreeRDP issue
[#14053](https://github.com/FreeRDP/FreeRDP/issues/14053). The practical
workarounds were:

- disable file clipboard with `-clipboard:files-to:off`, or
- use KRDC instead of the native Wayland FreeRDP client.

Both avoid the crash but lose the native Wayland clipboard integration.

## 2. Root cause

In FreeRDP 3.31.0, the `cliprdr` worker thread calls UWAC clipboard helpers that
dispatch the default Wayland event queue. The main display loop dispatches the
same queue concurrently. libwayland 1.24 treats that overlap as a fatal
protocol/threading error and aborts the process.

The fix is not a server-side xrdp change and it is not the older geometry fix
from PR #13904. It is a client clipboard-threading fix.

## 3. What PR #14177 changes

PR #14177 moves clipboard Wayland operations onto the display thread while
keeping blocking pipe reads on the clipboard worker. The important mechanics
are:

- format-list and receive requests are handed to the display thread through a
  single pending request plus a wakeup event;
- the worker waits for completion, preserving callback order and the lifetime of
  borrowed arguments;
- the handoff lock is released before invoking UWAC so callback re-entry is
  safe;
- a pending request is withdrawn on disconnect, and if execution has already
  started the worker waits for completion before releasing arguments;
- `UwacClipboardDataGetFd` is added to the UWAC clipboard API;
- converted non-file clipboard data is returned correctly (the second commit in
  the PR).

The backport touches 11 files with **+848/−27** lines in the applied form:

```text
client/Wayland/CMakeLists.txt
client/Wayland/test/CMakeLists.txt
client/Wayland/test/TestWaylandClipboard.c
client/Wayland/wlf_cliprdr.c
client/Wayland/wlf_cliprdr.h
client/Wayland/wlfreerdp.c
uwac/include/uwac/uwac.h
uwac/libuwac/CMakeLists.txt
uwac/libuwac/test/CMakeLists.txt
uwac/libuwac/test/TestUwacClipboard.c
uwac/libuwac/uwac-clipboard.c
```

The upstream PR targets master (3.33.1-dev at the time of this backport). Both
patch forms are included:

- `patches/freerdp-3.31.0-pr14177-applied.patch` — complete, ready to apply to
  pristine FreeRDP 3.31.0
- `patches/pr14177-upstream.patch` — original upstream PR patch for reference

The only backport adaptation is enabling the UWAC test directory with
`add_subdirectory(test)` in `uwac/libuwac/CMakeLists.txt`; the upstream patch
assumes a different test-enable context.

Patch hashes:

```text
145b05e99b1ae12ceaa162b5748b5a4fcad50b26f77ead343d89ca54f7c8536e  applied patch
a804671920cad980574193708df3d8c7f821258f548ba75e2c290790c87d3c19  upstream patch
```

## 4. Validation

The PR adds two regression tests:

- `TestUwacClipboard`
- `TestWaylandClipboard`

Both passed **five consecutive runs** on the build host:

```text
TestUwacClipboard      Passed
TestWaylandClipboard   Passed
100% tests passed, 0 tests failed out of 2
```

Additional checks:

- `wlfreerdp --version` reports `FreeRDP version 3.31.0`
- the artifact loads its bundled `libuwac0.so.0`, `libfreerdp*.so.3`, and
  `libwinpr3.so.3`, not the system copies
- the patched `libuwac` exports both `UwacClipboardDataGet` and
  `UwacClipboardDataGetFd`
- the applied patch passes `git apply --check` against a pristine FreeRDP
  3.31.0 checkout
- a live RDP session was not opened as part of the automated build validation;
  the first interactive connection remains the real-world check

## 5. Tested platform

| Item | Value |
|---|---|
| Hardware | Orange Pi 4A (Allwinner T527, aarch64) |
| OS | Ubuntu 26.04 (resolute), `AurealNix Kubuntu 0.4.1` image |
| Kernel | `6.18.44-g61025ec85b88` |
| Session | Wayland (`XDG_SESSION_TYPE=wayland`) |
| libwayland | 1.24.0 |
| glibc | 2.43 |
| FreeRDP | 3.31.0 + PR #14177 |
| Compiler | GCC 15.2.0 |
| Build tools | CMake 4.2.3, Ninja 1.13.2 |
| Architecture | aarch64 / arm64 |

This is a dynamically linked aarch64 build. It is intended for Ubuntu 26.04 or
a compatible aarch64 Wayland system. A system with an older glibc or different
library ABI may need a rebuild from the patch and the documented CMake options.

## 6. What is in the archive

Extract `freerdp-3.31.0-pr14177-aarch64.7z` to get:

```text
freerdp-3.31.0-pr14177/
├── README.md
├── LICENSE
├── BUILD-OPTIONS.txt
├── PROVENANCE.txt
├── SHA256SUMS
├── SYMLINKS.txt
├── TEST-RESULTS.txt
├── run-wlfreerdp.sh
├── provenance/
│   ├── freerdp-3.31.0-pr14177-applied.patch
│   └── pr14177-upstream.patch
└── usr/
    ├── bin/wlfreerdp
    ├── include/...
    └── lib/aarch64-linux-gnu/
        ├── libfreerdp*.so*
        ├── libuwac0.so*
        └── libwinpr*.so*
```

The artifact is self-contained in its private `usr/` tree. It does not install
anything into `/usr`, does not need `sudo`, and does not replace the system
FreeRDP libraries.

## 7. Extract and install (user-local)

Install 7-Zip if needed:

```sh
sudo apt install 7zip
```

Extract into a generic user-local binary directory:

```sh
mkdir -p "$HOME/Binaries"
7z x freerdp-3.31.0-pr14177-aarch64.7z -o"$HOME/Binaries"
chmod +x "$HOME/Binaries/freerdp-3.31.0-pr14177/run-wlfreerdp.sh"
```

The archive stores symlinks; use a 7-Zip build that supports them (current
Ubuntu `7zip`, `7zz`, or `7za` on Linux). The extracted tree should contain
`libuwac0.so.0 -> libuwac0.so.0.2.0`, for example.

Create user-local commands:

```sh
mkdir -p "$HOME/.local/bin"
ln -sfn "$HOME/Binaries/freerdp-3.31.0-pr14177/run-wlfreerdp.sh" "$HOME/.local/bin/wlfreerdp"
ln -sfn "$HOME/Binaries/freerdp-3.31.0-pr14177/run-wlfreerdp.sh" "$HOME/.local/bin/wlfreerdp3"
```

Ensure `~/.local/bin` is in `PATH`:

```sh
case ":$PATH:" in
  *":$HOME/.local/bin:"*) ;;
  *) export PATH="$HOME/.local/bin:$PATH" ;;
esac
```

Add that `PATH` adjustment to `~/.profile` or `~/.bashrc` if it is not already
present.

## 8. Usage and environment variables

### Recommended: use the wrapper

The wrapper resolves symlinks, prepends the bundled library directory to
`LD_LIBRARY_PATH`, and then executes the patched binary:

```sh
wlfreerdp --version

wlfreerdp \
  /v:example-host \
  /u:username \
  /w:1440 /h:900 \
  -themes -wallpaper -decorations
```

The wrapper does not prompt for a password; FreeRDP will ask interactively if
`/p` is omitted. Avoid putting passwords in shell history.

### Manual environment

If invoking `usr/bin/wlfreerdp` directly, set the library path yourself:

```sh
export FREERDP_ROOT="$HOME/Binaries/freerdp-3.31.0-pr14177"
export LD_LIBRARY_PATH="$FREERDP_ROOT/usr/lib/aarch64-linux-gnu${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export PATH="$HOME/.local/bin:$PATH"

"$FREERDP_ROOT/usr/bin/wlfreerdp" --version
```

`FREERDP_ROOT` is only a convenience variable for these commands; FreeRDP does
not read it.

### Variable reference

| Variable | Required? | Purpose |
|---|---|---|
| `LD_LIBRARY_PATH` | Yes, if bypassing the wrapper | Must point at `.../usr/lib/aarch64-linux-gnu` so the patched `libuwac` and bundled FreeRDP libraries are used |
| `PATH` | For `wlfreerdp` command | Must include `$HOME/.local/bin` if using the symlinks |
| `XDG_RUNTIME_DIR` | Standard Wayland | Normally set by the desktop session; needed to connect to the compositor |
| `WAYLAND_DISPLAY` | Standard Wayland | Normally set by the desktop session; e.g. `wayland-0` |
| `FREERDP_PLUGIN_PATH` | Optional | External FreeRDP plugin directory. This build has no external plugin directory; the wrapper sets it only if one exists |
| `FREERDP_ADDIN_PATH` | Optional | External addin directory; not needed for this build |
| `FREERDP_EXTENSION_PATH` | Optional | External extension directory; not needed for this build |
| `WLOG_LEVEL` | Optional | FreeRDP/WinPR logging level, e.g. `DEBUG` |

Do **not** mix the system `libfreerdp3.so.3` or `libuwac0.so.0` with this
binary. The patched client expects the bundled libraries; the wrapper handles
that automatically. The old distro `wlfreerdp` package does not contain
`UwacClipboardDataGetFd` and does not have this fix.

If launching from a minimal environment outside the desktop session, set the
Wayland variables explicitly:

```sh
export XDG_RUNTIME_DIR="/run/user/$(id -u)"
export WAYLAND_DISPLAY=wayland-0
```

For troubleshooting:

```sh
WLOG_LEVEL=DEBUG wlfreerdp /v:example-host /u:username
```

## 9. Uninstall

The artifact is user-local; removing it does not affect system packages:

```sh
rm -f "$HOME/.local/bin/wlfreerdp" "$HOME/.local/bin/wlfreerdp3"
rm -rf "$HOME/Binaries/freerdp-3.31.0-pr14177"
```

If the distro Wayland client was removed and you want it back:

```sh
sudo apt install freerdp-wayland freerdp3-wayland
```

## 10. Build notes

The artifact was built from pristine FreeRDP 3.31.0 with the applied backport
and these relevant options:

```text
CMAKE_BUILD_TYPE=Release
CMAKE_INSTALL_PREFIX=/usr
CMAKE_INSTALL_LIBDIR=lib/aarch64-linux-gnu
WITH_WAYLAND=ON
WITH_X11=OFF
WITH_CLIENT=ON
WITH_CLIENT_COMMON=ON
WITH_CLIENT_CHANNELS=ON
WITH_CLIENT_SDL=OFF
WITH_SERVER=OFF
WITH_FFMPEG=ON
WITH_ALSA=ON
WITH_PULSE=ON
WITH_OPUS=ON
WITH_CUPS=ON
WITH_FUSE=ON
WITH_PCSC=ON
WITH_KRB5=ON
WITH_CAIRO=OFF
WITH_VAAPI=OFF
BUILD_TESTING=ON
```

The full list is in `BUILD-OPTIONS.txt` inside the archive. `CMAKE_INSTALL_PREFIX`
was set to `/usr` only to produce a conventional layout inside the staging
tree; nothing was installed into the host `/usr`. The build tree is not
included; the ready-to-use artifact is in the `.7z` archive.

## 11. Provenance and license

- FreeRDP: <https://github.com/FreeRDP/FreeRDP>
- PR #14177: <https://github.com/FreeRDP/FreeRDP/pull/14177>
- Issue #14053: <https://github.com/FreeRDP/FreeRDP/issues/14053>
- PR author: Lorenzo Marroccoli
- License: Apache License 2.0; the FreeRDP license text is in
  [`LICENSE`](./LICENSE)

The patch and binary are provided as-is. PR #14177 is not merged upstream, so
treat this as a local backport rather than a supported distro package.
