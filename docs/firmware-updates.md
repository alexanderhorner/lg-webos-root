# Firmware updates

> Written from the C6 (`O26_DVB_EU`, `43.21.98`) run. Build-specific
> behaviour that differs on other boards — including update-survival
> caveats — is tracked in [boards.md](boards.md).

What is known about updating a rooted webOS 11.2.0 TV — what the newest
firmware changes, what an update does to the root stack, and a general
procedure for updating without losing more than necessary. Recorded
2026-12-11; the live set was on `43.21.98` (rooted 2026-11-15, see
[README](../README.md)). Read [safety.md](safety.md) first — everything
there applies here.

## TL;DR

- **Newest build:** `43.22.38` (2026-12-01), a minor follow-up to
  `43.21.98`. No itemised changelog, no known feature or security changes.
- **The root route survives it:** the LS2 `addManifestsDir` loader is
  confirmed working on `43.22.38` for this platform (`HE_DTV_W26O_AFABATAA`,
  the OLED C6/G6 DVB board). Losing root permanently is not the risk.
- **Whether an existing root install survives the update is not proven.**
  One first-hand report kept everything (USB update), another had to
  re-root (OTA). Plan for re-rooting.
- **Default recommendation: stay on `43.21.98`.** The update offers nothing
  documented, and the update block costs nothing to keep. Revisit when a
  build fixes something you actually hit, or when an O26 OTA-survival
  report exists.

## Newest firmware: 43.22.38

| | |
|---|---|
| Version | `43.22.38` (webOS still `11.2.0`, build `11.2.0-3523` vs `3519`) |
| Listed | 2026-12-01 on LG support (US C6 page), for the 2026 C6/G6 line |
| Rollout | Regional waves; EU C6 sets confirmed on it by 2026-12-05 |
| Changelog | None itemised. Second-hand official line: "Fixed minor issues related to the software" |
| Security fixes | None identified by anyone |

Community findings (The Tech Giant, videos of 2026-12-02 and 2026-12-04,
tested on a G6): a gamma/EOTF tracking issue in normal Filmmaker Mode is
**still present** on `43.22.38`; Game Optimizer modes are unaffected; a
workaround is disabling 4:4:4 Pass Through. Nothing in the update is
relevant to the root setup.

Sources: [LG US support, OLED48C6AUA.AUS](https://www.lg.com/us/support/product/lg-OLED48C6AUA.AUS?tab=1)
(lists `43.22.38` 2026-12-01 above `43.21.98` 2026-10-30),
[Reddit r/LGOLED thread](https://www.reddit.com/r/LGOLED/comments/1y6btln/new_firmware_for_lg_c6g6_version_432238),
[43.22.38 video](https://www.youtube.com/watch?v=dHLCT3rB-BE),
[4:4:4 workaround video](https://www.youtube.com/watch?v=4jW8tdjsGbo).

## Root status on 43.22.x

- [cani.rootmy.tv](https://cani.rootmy.tv/) (data embedded in its app,
  checked 2026-12-11) records the LS2 manifest route as working up to
  **`43.22.38`** for `HE_DTV_W26O_AFABATAA` — the platform the OLED C68LA
  maps to. The Japan-market variant (`AFABJAAA`) is only confirmed to
  `43.21.98`.
- [manifestbro](https://github.com/slatinsky/manifestbro) (the packaged
  form of the same route) has a confirmed-working report on an EU C6
  (`43.22.38`, 2026-12-05, [issue #12](https://github.com/slatinsky/manifestbro/issues/12))
  and on `43.22.27`/`43.22.04` for other boards.
- **manifestbro needs no Developer Mode app** — re-rooting does not
  violate the "never reinstall Dev Mode while rooted" rule.

## What an update does to the root stack

The firmware replaces the read-only system partitions (kernel, rootfs).
Everything in [post-root.md](post-root.md) lives on `/var`,
`/media/developer` and `/var/luna/preferences` — user partitions an update
does not deliberately wipe — but re-rooting evidence shows the re-install
is where things go wrong:

| Component | Expected after update | Evidence / risk |
|---|---|---|
| Root SSH, `/var/lib/webosbrew` | Should survive (on `/var`) | Kept intact in one report (USB update, C5, 43.21.77→.96) |
| HBC under `/media/developer` | Present but may deregister | On 43.21.96, LG's `start-devmode.sh` deletes `/var/luna/preferences/devmode_enabled` when it rejects the Dev Mode session; SAM then unregisters **every** app under `/media/developer` (files stay on disk). Recovery: recreate the flag, `systemctl restart sam`, persist via an `init.d` hook |
| `/media/developer` itself | Firmware-dependent | On 43.21.87 (other board) `devmode.sh` runs `rm -rf /media/developer` when the Dev Mode app is absent — this setup removed that app at root time. This C6 build has no such script (verified by weeks of working persistence), but an update can change devmode scripts: check this path first after any update |
| Glasshouse | Returns only if HBC's `startup.sh` runs | Its hooks live in `/var/lib/webosbrew/init.d/` and are re-applied at each boot by that script; if root re-establishment fails, home takeover, hosts block and service masks are all gone at once |
| `/etc/hosts` update block | Re-created by Glasshouse's boot hook | Gone between update and first successful hook run — the TV can phone home in that window |
| Flagship risk | Re-root instead of repair | OTA reporter had to re-root after the TV **force-updated mid-session with auto-update off** — blocking via HBC flags alone is not reliable prevention |

First-hand reports: root kept —
[USB update, OLED42C55LA, slopbro#73](https://github.com/throwaway96/slopbro/issues/73)
(2026-12-03); re-root needed —
[OTA, OLED48C3PUA, own-your-glass#14](https://github.com/JulioFerrero/own-your-glass/issues/14)
(2026-12-02). Neither is this platform; nobody has published an O26
OTA-survival report or a Glasshouse-on-43.22.x report yet.

## General update guide

Applies to any rooted webOS TV; written for this setup. Work through it in
order; do not skip the backup or the rootability check.

### 1. Decide whether to update at all

- LG ships no changelogs. If you cannot name what the new build fixes for
  you, do not update — [stay blocked](#5-keep-it-blocked).
- Check the **target build is rootable** before anything else:
  [cani.rootmy.tv](https://cani.rootmy.tv/), the
  [manifestbro](https://github.com/slatinsky/manifestbro) and
  [slopbro](https://github.com/throwaway96/slopbro) issue trackers. If the
  target build is listed patched or unverified, wait.
- Check someone has already updated **your platform** with root intact, or
  accept that you may be the report.

### 2. Back up (before every update)

Over root SSH, from your computer (keep archives off public repos — they
contain tokens):

```sh
ssh root@<tv-ip> 'tar czf /tmp/root-backup.tgz \
    /var/lib/webosbrew /var/lib/tvweb /home/root/.ssh /var/luna/preferences' \
  && scp root@<tv-ip>:/tmp/root-backup.tgz . \
  && ssh root@<tv-ip> 'rm -f /tmp/root-backup.tgz'
```

Also record the current state for comparison afterwards:

```sh
ssh root@<tv-ip> 'cat /etc/os-release; uname -a; \
  ls /var/lib/webosbrew/init.d/ /var/lib/tvweb/ /media/developer/apps/usr/palm/services/; \
  cat /etc/hosts'
```

Confirm the escape hatches exist **now**, not after: `ssh root@<tv-ip> id`
returns `uid=0`, and the re-root tooling (manifestbro) runs from your
computer against this TV.

### 3. Lift the update block

Update delivery is blocked in three places; lift all of them:

1. **Homebrew Channel:** Settings → "Block system updates" off (or remove
   `/var/luna/preferences/webosbrew_block_updates`).
2. **Glasshouse:** dashboard → System updates → unblock (this is the flag
   that also writes the hosts entries).
3. **Router/DNS:** if `snu/su/su-ssl/snu-dev/su-dev/nsu.lge.com` are
   blocked router-side, unblock them.

Note the on-device hosts block is **not** a reliable prevention on its own:
webOS's update check can run before webosbrew's startup scripts
([webos-homebrew-channel#96](https://github.com/webosbrew/webos-homebrew-channel/issues/96)),
and one TV force-updated with auto-update off. Router-level DNS blocking
is the dependable layer; the flags are convenience. If a stale "update
available" notification survives unblocking, delete
`/mnt/lg/cmn_data/swupdate/Image_Update_Info.xml` and
`Package_Update_Info.xml`.

### 4. Update, then verify

Use the TV's own **OTA** path (Settings → Support → Software Update →
check now). This repo's rule is no USB firmware flashing — a wrong or
foreign EPK is a guaranteed brick, and there is no recovery mode. The
update takes ~10 minutes with several reboots; do not cut power.

After the final reboot, verify in this order and stop at the first
failure:

1. `ssh root@<tv-ip> id` → `uid=0(root)`? Root and dropbear came back.
2. `/media/developer/apps/usr/palm/services/org.webosbrew.hbchannel.service`
   exists, and HBC reports root (`checkRoot=true`). If apps are missing
   from the launcher but the files exist: recreate
   `/var/luna/preferences/devmode_enabled` (content `1`, mode 644), then
   `systemctl restart sam`, then add an `init.d` hook that keeps the flag
   alive.
3. `/media/developer` still exists at all (if wiped: restore HBC from the
   Homebrew repository or re-root with manifestbro).
4. Glasshouse: dashboard answers on port 8080, custom Home is in front,
   `/etc/hosts` has the `lge.com` entries again, the debloat masks are
   active (`/run/systemd/transient`).
5. Apps, inputs, casting, picture settings behave; the custom launcher
   still loads.
6. Only now: [re-block](#5-keep-it-blocked), and keep the backup until a
   few cold boots have passed.

If root is gone at step 1: re-root with
[manifestbro](https://github.com/slatinsky/manifestbro) (no Dev Mode
needed) or the documented [route](rooting.md) — the target build was
checked rootable in step 1, so this is a repair, not a loss. If the new
build is somehow patched: you have a stock TV that works; do not attempt
USB downgrades.

### 5. Keep it blocked

After any update (or instead of one), re-apply all three layers: HBC
flag, Glasshouse "Block TV software updates", router-level DNS block of
the LG update hosts. Glasshouse describes the stakes plainly: the block
"stops the TV installing LG's system updates, which can take away the
access Glasshouse runs with" — see the [OTA trade-off](safety.md#the-ota-trade-off)
in safety.md.

## Not verified here

- Whether `43.22.38` has reached the German OLED77C68LA variant (LG's
  regional listings were not retrievable; rollout is by region).
- Any first-hand OTA on this platform (`HE_DTV_W26O_AFABATAA`) — the two
  survival reports are other boards and `43.21.x` targets.
- Glasshouse / Home takeover behaviour on `43.22.x`.
- The live TV was in deep standby when this was researched; the "on
  `43.21.98`, rooted" baseline is from the 2026-11-15 run, not a fresh
  probe.
