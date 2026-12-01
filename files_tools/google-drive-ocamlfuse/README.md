# google-drive-ocamlfuse 0.9.0 for Orange Pi 4A (Ubuntu 26.04 / arm64)

| | |
| :--- | :--- |
| **Package** | `google-drive-ocamlfuse_0.9.0-1ubuntu1_arm64.deb` |
| **Target** | Ubuntu 26.04 / `libfuse3-4` / aarch64 |
| **Upstream** | [astrada/google-drive-ocamlfuse](https://github.com/astrada/google-drive-ocamlfuse) |
| **Upstream tag** | `v0.9.0` |
| **License** | MIT |

This package mounts Google Drive as a normal local directory using FUSE. After a one-time OAuth login, files can be read, written, renamed, and deleted through the mountpoint:

```text
/media/gdrive
```

The package is a manual-mount utility. It does **not** install a systemd service and does **not** mount automatically at boot.

---

## 1. Tested Environment

| Item | Value |
| :--- | :--- |
| Hardware | Orange Pi 4A (Allwinner T527) |
| OS | Ubuntu 26.04 LTS (Resolute Raccoon) |
| Image | AurealNix Kubuntu 0.4.1 - Orange Pi 4A |
| Kernel | `6.18.44-g61025ec85b88` |
| Architecture | `aarch64` / `arm64` |
| FUSE | `fuse3 3.18.2-1`, `libfuse3-4 3.18.2-1` |
| Browser used for login | Falkon |
| Package | `google-drive-ocamlfuse 0.9.0-1ubuntu1` |
| Mountpoint | `/media/gdrive` |
| Test date | 2026-12-01 |

Read/write access was verified by creating, reading, and deleting a file through the mounted filesystem.

> This package requires `libfuse3.so.4` from Ubuntu 26.04's `libfuse3-4`. It is **not** the Debian 12 / Raspberry Pi package, which links against `libfuse3.so.3`.

---

## 2. Directory Contents

| File | Purpose |
| :--- | :--- |
| `google-drive-ocamlfuse_0.9.0-1ubuntu1_arm64.deb` | Prebuilt aarch64 package |
| `google-drive-ocamlfuse_0.9.0-1ubuntu1_arm64.deb.sha256` | Package checksum |
| `README.md` | This guide |

Verify the package before installing:

```bash
cd files_tools/google-drive-ocamlfuse
sha256sum -c google-drive-ocamlfuse_0.9.0-1ubuntu1_arm64.deb.sha256
```

Expected SHA-256:

```text
c81afdc45a1612382a35d16bc3dd7a880377395b82d54908cebf00db3403a392
```

---

## 3. Install

```bash
sudo apt update
sudo apt install ./google-drive-ocamlfuse_0.9.0-1ubuntu1_arm64.deb
```

`apt` resolves the runtime dependencies:

- `libc6 (>= 2.35)`
- `libgcc-s1`
- `fuse3`
- `libfuse3-4`
- `libcurl3t64-gnutls`
- `libssl3t64`
- `libsqlite3-0`
- `libgmp10`
- `zlib1g`

Verify:

```bash
google-drive-ocamlfuse -version
dpkg-query -W -f='${Package} ${Version} ${Architecture}\n' google-drive-ocamlfuse
ldd "$(command -v google-drive-ocamlfuse)" | grep -E 'not found|fuse3|curl' || true
```

Create the mountpoint as your desktop user:

```bash
sudo install -d -o "$USER" -g "$USER" -m 0755 /media/gdrive
```

Do **not** run `google-drive-ocamlfuse` itself with `sudo`.

---

## 4. Create Your Own Google OAuth Client

No OAuth credentials are included in this repository or in the `.deb`. Each user must create their own Google OAuth client.

Use a **Desktop app** OAuth client, not a Web application client. The desktop client supports the loopback redirect:

```text
http://127.0.0.1:8080/oauth2callback
```

### 4.1 Google Cloud Console

1. Open <https://console.cloud.google.com/> and create or select a project.
2. Go to **APIs & Services → Library**, search for **Google Drive API**, and enable it.
3. Go to **APIs & Services → OAuth consent screen**:
   - Choose **External** for a personal Gmail account, or **Internal** for a Google Workspace organization.
   - Set an application name and support email.
   - If the app is in testing mode, add your Google account under **Test users**.
   - Add the scope `https://www.googleapis.com/auth/drive`.
4. Go to **APIs & Services → Credentials → Create credentials → OAuth client ID**.
5. Select **Desktop app** as the application type.
6. Copy the generated **Client ID** and **Client secret**. Do not commit them.

### 4.2 Store the Credentials Locally

Create a private environment file:

```bash
install -d -m 0700 "$HOME/.config/gdrive-ocamlfuse"
umask 077
cat > "$HOME/.config/gdrive-ocamlfuse/oauth-client.env" <<'EOF'
GDRIVE_CLIENT_ID="<YOUR_CLIENT_ID>"
GDRIVE_CLIENT_SECRET="<YOUR_CLIENT_SECRET>"
EOF
chmod 600 "$HOME/.config/gdrive-ocamlfuse/oauth-client.env"
```

Replace the two placeholders with your own values. The file must remain readable only by your user.

The repository `.gitignore` excludes `oauth-client.env` and `.gdfuse/` to reduce the chance of committing credentials accidentally.

---

## 5. First Login and Mount

Run this from the OPI desktop session as the normal user, with Falkon available.

### 5.1 Load the Credentials

```bash
set -a
. "$HOME/.config/gdrive-ocamlfuse/oauth-client.env"
set +a
```

### 5.2 Start the Authorization Flow

```bash
google-drive-ocamlfuse \
  -label default \
  -id "$GDRIVE_CLIENT_ID" \
  -secret "$GDRIVE_CLIENT_SECRET" \
  -port 8080 \
  -browser falkon \
  /media/gdrive
```

What happens:

1. The program starts a loopback callback listener on `127.0.0.1:8080`.
2. Falkon opens the Google authorization page.
3. Sign in with the Google account that owns the Drive you want to mount.
4. Approve the Drive scope.
5. Google redirects to the local callback.
6. The program exchanges the authorization code for a refresh token and mounts `/media/gdrive`.

The authorization page must be approved within about five minutes, or the program times out. If it times out, rerun the command.

> The callback is on `127.0.0.1`. The browser must be running on the OPI itself, or port `8080` must be forwarded to the OPI. A browser on another machine cannot reach the OPI's loopback interface without a tunnel.

### 5.3 If Falkon Does Not Open Automatically

Create a tiny browser launcher that records the authorization URL and exits cleanly:

```bash
mkdir -p "$HOME/.local/bin"
cat > "$HOME/.local/bin/gdrive-open-url" <<'EOF'
#!/bin/sh
printf '%s\n' "$1" > "$HOME/.gdrive-auth-url"
exit 0
EOF
chmod 0755 "$HOME/.local/bin/gdrive-open-url"
```

Start the login in the background:

```bash
rm -f "$HOME/.gdrive-auth-url"

nohup setsid google-drive-ocamlfuse \
  -label default \
  -id "$GDRIVE_CLIENT_ID" \
  -secret "$GDRIVE_CLIENT_SECRET" \
  -port 8080 \
  -browser "$HOME/.local/bin/gdrive-open-url" \
  /media/gdrive >/tmp/gdrive-auth.log 2>&1 < /dev/null &

for i in 1 2 3 4 5 6 7 8; do
  [ -s "$HOME/.gdrive-auth-url" ] && break
  sleep 1
done

falkon "$(cat "$HOME/.gdrive-auth-url")"
```

Approve the page in Falkon. The background process mounts the filesystem after the callback succeeds.

For a remote browser only, forward the port first:

```bash
ssh -N -L 8080:127.0.0.1:8080 <user>@<opi-ip>
```

Then run the login command on the OPI and open the URL in the remote browser.

---

## 6. Verify the Mount

```bash
mountpoint /media/gdrive
findmnt /media/gdrive
ls -la /media/gdrive | head
```

A successful mount looks similar to:

```text
TARGET        SOURCE                 FSTYPE
/media/gdrive google-drive-ocamlfuse fuse.google-drive-ocamlfuse
```

Test read/write access:

```bash
TEST="/media/gdrive/write-test-$(date +%s).txt"
printf 'google-drive-ocamlfuse test\n' > "$TEST"
cat "$TEST"
rm -f "$TEST"
```

Do not use `sudo` for these operations. FUSE maps the mount to the user who started it.

---

## 7. Unmount and Remount

Unmount cleanly:

```bash
fusermount3 -u /media/gdrive
```

If the mount is busy:

```bash
fusermount3 -uz /media/gdrive
```

Remount later. The saved token means no new OAuth consent is needed:

```bash
google-drive-ocamlfuse -label default /media/gdrive
```

For a background mount:

```bash
nohup setsid google-drive-ocamlfuse \
  -label default \
  /media/gdrive >/tmp/gdrive-mount.log 2>&1 < /dev/null &
```

Check the log if it does not mount:

```bash
tail -n 50 /tmp/gdrive-mount.log
```

### Multiple Accounts

Use a different label and mountpoint for each account:

```bash
google-drive-ocamlfuse -label work /media/gdrive-work
```

Each label has separate token state under `~/.gdfuse/<label>/`.

---

## 8. OAuth State and Security

The refresh token is stored locally under:

```text
~/.gdfuse/default/
```

Protect it:

```bash
chmod 700 "$HOME/.gdfuse" "$HOME/.gdfuse/default"
```

Never commit these paths:

- `~/.gdfuse/`
- `~/.config/gdrive-ocamlfuse/oauth-client.env`
- Any browser authorization URL containing `code=`
- Terminal logs containing authorization or token values

To revoke access:

1. Open <https://myaccount.google.com/permissions>.
2. Remove the Google Drive application.
3. Unmount and delete the local state:

```bash
fusermount3 -u /media/gdrive 2>/dev/null || true
rm -rf "$HOME/.gdfuse/default"
rm -f "$HOME/.config/gdrive-ocamlfuse/oauth-client.env"
```

---

## 9. Troubleshooting

### `redirect_uri_mismatch`

The OAuth client is not a Desktop app client. Create an OAuth client with application type **Desktop app** and use its client ID and secret.

### `Access blocked` / app not verified

For a personal testing app, add your Google account under **OAuth consent screen → Test users**. For organizational use, use an Internal app or complete Google's verification process.

### `Error opening URL`

The browser command failed. Use `-browser falkon`, or use the `gdrive-open-url` helper in section 5.3.

### `Cannot retrieve verification code: Timeout expired`

The five-minute callback window elapsed. Unmount any stale mount and rerun the login command:

```bash
fusermount3 -u /media/gdrive 2>/dev/null || true
```

### `Transport endpoint is not connected`

The FUSE process was interrupted. Force-unmount and remount:

```bash
fusermount3 -uz /media/gdrive
nohup setsid google-drive-ocamlfuse -label default /media/gdrive >/tmp/gdrive-mount.log 2>&1 < /dev/null &
```

### `libfuse3.so.3: cannot open shared object file`

This package is built for Ubuntu 26.04's `libfuse3.so.4`. Do not install this package on Debian 12 or another system that only provides `libfuse3.so.3`. Use the matching Debian 12 package instead.

### Port `8080` is already in use

Check and stop the stale listener:

```bash
ss -ltnp | grep ':8080'
```

Then rerun the login command.

### Permission denied when mounting

Check `/dev/fuse` and group membership:

```bash
ls -l /dev/fuse
id
```

If needed, add your user to the `fuse` group and log in again:

```bash
sudo usermod -aG fuse "$USER"
```

---

## 10. Package Provenance

- Upstream source: <https://github.com/astrada/google-drive-ocamlfuse>
- Tag: `v0.9.0`
- Commit: `a8cb114cda16abd7518a0ef24a18805adc949f11`
- Build host: Debian 12 arm64 container under QEMU on a Proxmox host
- Build dependencies: OCaml 4.13.1, Dune 3.22.2, opam, FUSE3, libcurl-gnutls, SQLite3
- Max required glibc symbol: `GLIBC_2.35`
- Local compatibility adjustment: the binary's `NEEDED` entry was changed from `libfuse3.so.3` to `libfuse3.so.4` so it loads Ubuntu 26.04's `libfuse3-4`
- License: MIT

The package does not contain OAuth credentials, access tokens, account names, or host-specific state.
