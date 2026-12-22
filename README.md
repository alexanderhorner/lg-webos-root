# LG webOS 11 root

How current-generation LG OLED TVs on webOS 11 were rooted and what runs on
top of the root — written so the setup can be understood, reproduced, and
reverted.

Rooted on two generations so far:

| TV | Board | Firmware | webOS build | Date |
|---|---|---|---|---|
| LG OLED77C68LA (2026 C6) | `O26_DVB_EU` | `43.21.98` | `11.2.0-3519` | 2026-11-15 |
| LG OLED65C2PUA (2022 C2) | `o22` / `mullet` | `43.21.94` | `11.2.0-3712` | 2026-12-22 |

Kernel `6.12.44-352` (aarch64) on both.

## Why this exists

The jsserver root route (patched October 2026) no longer works on these
firmware generations. What still worked was the **Luna bus manifest loader**
— a route first described in
[SlopBro issue #73](https://github.com/throwaway96/slopbro/issues/73), built
on a [documented](https://webosose.org/docs/reference/ls2-api/com-webos-service-bus/)
bus API: a stock app that exposes the Luna bus to a web page, combined with
the download manager, is enough to get a script executed as root. From there,
the standard [webosbrew](https://github.com/webosbrew) stack takes over.

What this repo adds: a reproducible, stage-by-stage payload for that route, a
persistence path that does not depend on `start-devmode.sh`, and a record of
which details are **build-specific** — the same route needed different calls
and different failure handling on the two boards above.

## Contents

| Document | What it covers |
|---|---|
| [Rooting](docs/rooting.md) | The exploit chain stage by stage, and recovery if a boot comes up without root |
| [Boards and firmware](docs/boards.md) | Every build-specific finding, with which board it was seen on |
| [Post-root setup](docs/post-root.md) | webosbrew + Glasshouse: every change vs. stock and its revert path |
| [Firmware updates](docs/firmware-updates.md) | What updating does to the root stack; the newest firmware; a general update guide |
| [Safety](docs/safety.md) | Brick risks, hard rules, failure modes, how to unroot |
| [Payload](payload/README.md) | The files, the stages, and the two upstream companions to fetch |

## The short version

1. Launch the stock `com.webos.app.tinybrowser` at a LAN-hosted page via its
   `contentTarget` parameter.
2. From that page, `luna://com.webos.service.downloadmanager/download` places
   a manifest, a service file, and scripts under `/media/internal/downloads`.
3. `luna://com.webos.service.bus/removeManifestsDir` then `addManifestsDir`
   registers that directory as a Luna bus manifests dir.
4. Calling the declared service name (any method) runs its `Exec` as
   `uid=0`. One service per manifest.
5. Root executions, one stage each: install
   [Homebrew Channel](https://github.com/webosbrew/webos-homebrew-channel)
   via SlopBro's `autoroot.sh`, install a root SSH key, register HBC's
   Activity Manager autostart, then remove the Dev Mode app.
6. After reboot, `/var/lib/webosbrew/startup.sh` re-establishes root access
   (SSH) at every boot.

## Warning

**webOS TVs have no recovery mode.** A real brick means opening the panel and
reflashing the eMMC ([rootmy.tv/warning](https://rootmy.tv/warning)). This
setup was audited to stay off the brick paths, but read
[safety.md](docs/safety.md) before doing anything described here.
