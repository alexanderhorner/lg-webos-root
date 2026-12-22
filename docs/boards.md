# Boards and firmware

Everything the route depends on that turned out to be **build-specific**, and
where each fact was actually observed. The instructions in
[rooting.md](rooting.md) are written to work on both; where they have to
choose, the choice and the reason are here.

Read this before assuming a step will behave the same on another TV.

## The two verified runs

| | **A** | **B** |
|---|---|---|
| TV | LG OLED77C68LA (2026 C6) | LG OLED65C2PUA (2022 C2) |
| Board / codename | `O26_DVB_EU` | `o22` / `mullet` |
| SoC | — | LG1213 (AArch64) |
| Firmware | `43.21.98` | `43.21.94` |
| webOS build | `11.2.0-3519` | `11.2.0-3712` (`queue-qilian`) |
| Kernel | `6.12.44-352` | `6.12.44-352` |
| Rooted | 2026-11-15 | 2026-12-22 |

A is the original run this repo documented. B is a second run on an older
board, which is where most of the entries below come from. "Not observed" is
not "does not happen" — it means nobody wrote it down.

## Findings

| Behaviour | A — C6 `43.21.98` | B — C2 `43.21.94` |
|---|---|---|
| `addManifestsDir` on a directory holding manifests, service files, scripts and an IPK | worked | works, reply always contains `Not all manifests were loaded` — expected, not an error |
| Manifest declaring two `serviceFiles` | not observed | **only the first service registers**; the second never exists. One service per manifest. |
| `Skipping already loaded manifest <…>` on re-registration | not observed | reproduced on every re-run; services silently do not register. `removeManifestsDir` first fixes it. |
| `prisoner` can read `/tmp` | yes (the probe wrote and read `/tmp/root-probe-result`) | **no** — `ls /tmp` gives EACCES for the directory itself. Result files go to `/media/internal/downloads/` instead. |
| Root `Exec` context can see `/media/developer` | not observed | **no** — `…/hbchannel.service/bin/dropbear: not found`, and `ls` on the same path says no such directory. HBC's binaries can only be started from the boot activity, not from a manifest `Exec`. |
| `luna://com.webos.appInstallService/dev/remove` | worked; this is what the original write-up used | **absent**: `Unknown method "remove" for category "/dev"`. `ares-install -r` uses the same dead path. The public `appInstallService/remove` works. |
| `start-devmode.sh` in the Dev Mode package | absent (the repo's stated reason for using `registerActivity`) | absent as well: the package is installed into `/media/cryptofs/apps/…` and contains no shell scripts at all. autoroot still reports "does not verify start-devmode.sh signature". |
| When `/var/lib/webosbrew/` appears | implied at install | only after **HBC's first launch**, not after the installer. Nothing persists at boot before that. |
| `/var/luna/preferences/devmode_enabled` at boot | not observed | **deleted during boot** by the Dev Mode app's own session logic. SAM then unregisters every app in `/media/developer`, and the autostart chain (and with it the `init.d` hook that would restore the flag) stops running. Needs the guard hook in [rooting.md](rooting.md#stage-5--remove-the-dev-mode-app). |
| HBC `registerActivity` needed for boot persistence | yes | yes — verified across repeated cold boots |
| `luna://com.webos.service.sleep/shutdown/machineReboot` | used by autoroot's own alert | returns `rc=0` and does nothing. `/sbin/reboot` is a `systemctl` symlink; `systemctl reboot` works. |
| `luna-send` / `luna-send-pub` output from the Dev Mode shell | "regularly prints nothing" | prints nothing at all, even for calls that fail. Not a usable feedback channel; the page's `webOSServiceBridge` is. |
| webosbrew `sshd_enabled` flag + key → root SSH at boot | yes | yes |
| Update block via the `block_updates` flag → `/etc/hosts` | yes | yes (`/etc/hosts` is a tmpfs mount carrying the `lge.com` entries) |

## Deliberate choices

- **Result files go to `/media/internal/downloads/`.** It is the only path
  both the root `Exec` can write and the Dev Mode shell can read on B. The
  original run used `/tmp`, which works on A.
- **One service per manifest.** Matches upstream manifestbro, and it is the
  only shape observed to register more than one service on B.
- **`removeManifestsDir` before `addManifestsDir`.** Costless on A, mandatory
  on B.
- **The public `appInstallService/remove`.** Verified on B; the `/dev/`
  variant the original used is not present there. A has not been re-tested
  with the public method.
- **No `--leave-script` when calling autoroot.** It suppresses autoroot's
  rename of a `start-devmode.sh` that fails its signature check, which on
  some boards is what stops `devmode.sh` from running
  `rm -rf /media/developer`. Neither verified board has that file, so the
  flag only ever mattered as insurance.
- **Root SSH is claimed from a root `Exec`, not from telnet.** Same result,
  no interactive client, and it is proven before the Dev Mode app is touched.

## Open questions

- Where the route stops on `o22`. `43.21.94` works; nothing newer has been
  tried on that board, and the LG update hosts are blocked on the test unit.
- Whether A also hides `/media/developer` from the root `Exec` context, and
  whether it also deletes `devmode_enabled` at boot. Both went unobserved on
  A rather than being tested and found absent.
- Whether A accepts the public `appInstallService/remove`.
- Whether the two-service-manifest limit is a per-build leniency or a
  difference in how the manifest is written.
