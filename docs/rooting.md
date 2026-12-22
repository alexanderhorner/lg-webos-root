# Rooting

## Context and prior art

LG Developer Mode alone does not give root: its SSH shell is the `prisoner`
account (`uid=5965`/`uid=6739` depending on build), limited to installing and
debugging apps. The known software routes at the time:

- [RootMyTV](https://rootmy.tv) and the older SlopBro routes — for earlier
  firmware generations.
- The jsserver route (patched October 2026) — no longer works on these
  firmware generations.
- The **Luna bus manifest loader** route, described in
  [SlopBro issue #73](https://github.com/throwaway96/slopbro/issues/73) and
  confirmed persistent on a C4 at `43.21.96` — this is what works here, and
  what the stages below drive.

The underlying API is not secret:
[`com.webos.service.bus/addManifestsDir`](https://www.webosose.org/docs/reference/ls2-api/com-webos-service-bus/)
is documented in webOS OSE. Registering a *manifests directory* lets bus
clients declare services whose `Exec` the hub runs — as root.

Verified on two boards so far (`O26_DVB_EU` at `43.21.98`, `o22` at
`43.21.94`). The route is identical on both; several *details* are not.
Anything build-specific is called out inline and collected, with evidence,
in [boards.md](boards.md).

## Prerequisites

- A TV on webOS 11.2.0. Rooted successfully at `43.21.98` (2026 C6) and
  `43.21.94` (2022 C2); the primitives are long-standing webOS APIs.
- A machine on the same LAN serving [`payload/`](../payload/README.md) over
  HTTP — `ipconfig getifaddr en0` on macOS for the address.
- SlopBro's `autoroot.sh` and the Homebrew Channel IPK in `payload/root/`
  (not vendored; the [payload README](../payload/README.md) has the URLs and
  checksums).
- An ed25519 key to put on the TV's root account, at
  `payload/keys/authorized_keys` (see [payload/keys](../payload/keys/README.md)).
- Developer Mode enabled on the TV, for the shell and for launching the
  browser. Its shell is never root.

### Developer Mode setup

1. Create a free LG developer account at
   <https://webostv.developer.lge.com> (full guide: LG's
   [webOS TV CLI docs](https://webostv.developer.lge.com/develop/tools/webos-tv-cli-dev-guide)).
2. On the TV, install the **Developer Mode** app from the LG Content Store,
   sign in, and enable it — the TV reboots.
3. On the host, the commands here run via
   `npx --yes --package @webos-tools/cli <tool>`, so no global install is
   needed. Register the TV once: `ares-setup-device -a` (name, TV IP from
   Settings → Network, port 9922).
4. Pair once: `ares-novacom --device <device> --getkey` — accept the prompt
   on the TV and enter the passphrase it displays. Retry if the TV-side
   prompt times out first.
5. A Dev Mode session is time-limited (renew it in the app). It only matters
   until stage 2; the Dev Mode app is removed in stage 5.

webOS's sshd needs host-key algorithms modern OpenSSH refuses by default, so
a helper saves noise:

```sh
tvsh() { ssh -p 9922 -i ~/.ssh/<dev-mode-key> -o IdentitiesOnly=yes \
  -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa \
  prisoner@<tv-ip> "$@"; }
```

## How it works

- `com.webos.app.tinybrowser` launched with
  `{"contentTarget":"http://<lan-host>:18080/index.html?stage=…"}` loads an
  arbitrary page that still has a `PalmServiceBridge` / `webOSServiceBridge`
  — a privileged Luna bus client.
- From that page, `luna://com.webos.service.downloadmanager/download` places
  files in `/media/internal/downloads` (user partition, no exec permission).
- `luna://com.webos.service.bus/removeManifestsDir` then `addManifestsDir`
  with `{"prefix":"/media/internal/downloads","dirpath":"."}` registers that
  directory as a manifests dir. The removal matters: without it a previous
  scan answers `Skipping already loaded manifest` and the services silently
  never register.
- The reply also contains `Not all manifests were loaded`, because the bus
  parses *every* file in the directory as a manifest and the scripts and IPK
  are not JSON. The valid manifests still load. This message is expected.
- **One service per manifest.** A manifest carrying two `serviceFiles`
  registered only the first one on `43.21.94`.
- Each manifest points at a D-BUS service file (`Type=dynamic`) whose `Exec`
  must go through `/bin/sh` — downloaded files carry no executable bit.
- **Any** call to the declared service name (e.g.
  `luna://com.example.install/test` — the method is irrelevant) makes the hub
  launch the `Exec` as `uid=0`. Replies such as
  `com.example.probe is not running`, or a timeout, say nothing about whether
  the `Exec` ran; `Service does not exist` does mean registration failed.
  Judge by files on the TV.
- A wrapper must run its work **synchronously** (as `install-hbchannel.sh`
  does) or fully detach with `setsid … </dev/null >log 2>&1 &` — a
  half-detached child dies with the service process.
- The `Exec` context is narrower than a shell: it cannot write files that the
  Dev Mode shell reads from `/tmp`, and it does not see `/media/developer`.
  So result files go to `/media/internal/downloads/`, and HBC's own binaries
  (dropbear, telnetd) can only be started from the boot activity, never from
  a manifest `Exec`. Details in [boards.md](boards.md).
- Manifest services are transient: after a firmware or service restart a new
  registration is needed, and sometimes a new manifest ID.

## Stage 0 — probe

Proves one-shot `uid=0` execution with no side effects: `scripts/probe.sh`
writes `date`, `id`, `uname -a`, the build from `/etc/starfish-release` and
the device-tree model to `/media/internal/downloads/probe-result`.

```sh
npx --yes --package @webos-tools/cli ares-launch --device <device> \
  com.webos.app.tinybrowser \
  -p '{"contentTarget":"http://<lan-host>:18080/index.html?stage=probe"}'
tvsh 'cat /media/internal/downloads/probe-result'
```

`uid=0(root)` plus the expected build is the go/no-go for everything below.
If the trigger reply is an error or a timeout, ignore it — the file is the
answer.

## Stage 1 — Homebrew Channel

```sh
npx --yes --package @webos-tools/cli ares-launch --device <device> \
  com.webos.app.tinybrowser \
  -p '{"contentTarget":"http://<lan-host>:18080/index.html?stage=install"}'
tvsh 'cat /media/internal/downloads/install-result.log'
```

The root-executed `install-hbchannel.sh` runs SlopBro's `autoroot.sh` (with
`SCRIPT_DIR`/`IPK_SRC` pointing at the downloads, flag `--curl-insecure`),
which creates `/var/luna/preferences/devmode_enabled`, restarts
`appinstalld`, installs the HBC IPK via
`luna://com.webos.appInstallService/dev/install`, and runs HBC's
`elevate-service`.

Expect `uid=0`, `Homebrew Channel has been elevated`, `Rooting complete`,
`autoroot rc=0`, and HBC's directories under
`/media/developer/apps/usr/palm/{applications,services}/`.

**Launch Homebrew Channel once** — `/var/lib/webosbrew/` (`startup.sh`,
`init.d/`, `sshd/`) is created by HBC's first run, not by the installer, and
nothing persists at boot until it exists:

```sh
npx --yes --package @webos-tools/cli ares-launch --device <device> org.webosbrew.hbchannel
```

## Stage 2 — root SSH

Installs `payload/keys/authorized_keys` and enables webosbrew's sshd at boot.
Doing it here — from a root `Exec` — means SSH can be proven before the Dev
Mode app is removed, and needs no telnet client.

```sh
npx --yes --package @webos-tools/cli ares-launch --device <device> \
  com.webos.app.tinybrowser \
  -p '{"contentTarget":"http://<lan-host>:18080/index.html?stage=sshkey"}'
tvsh 'cat /media/internal/downloads/sshkey-result'
```

## Stage 3 — persistence

```sh
npx --yes --package @webos-tools/cli ares-launch --device <device> \
  com.webos.app.tinybrowser \
  -p '{"contentTarget":"http://<lan-host>:18080/index.html?stage=persist"}'
```

Calls `luna://org.webosbrew.hbchannel.service/registerActivity`. On both
verified boards this is what makes `jumpstart.sh` → `startup.sh` run at boot;
a `start-devmode.sh` hook, where one exists, has not been seen to matter.

## Stage 4 — cold boot, verify

```sh
ssh root@<tv-ip> id
# uid=0(root) gid=0(root) groups=0(root),10(wheel),506(pulse-access),509(se),777(crashd),996(lpadmin)
```

Check both halves, because they can diverge:

```sh
ls -ld /var/luna/preferences/devmode_enabled     # SAM needs this to exist
ls -d /media/developer/apps/usr/palm/applications/org.webosbrew.hbchannel
```

If SSH does not answer, do not proceed to stage 5 — see
[recovery](#if-a-boot-comes-up-without-root).

Once SSH works across a cold boot, close the failsafe telnet:

```sh
touch /var/luna/preferences/webosbrew_telnet_disabled
killall telnetd 2>/dev/null || true
```

## Stage 5 — remove the Dev Mode app

The app must not stay installed, but removing it is the one step with real
downside, so guard it first. On at least one build the app deletes
`devmode_enabled` during boot; SAM then unregisters everything in
`/media/developer`, HBC's autostart stops running, and `startup.sh` — which
holds the hook that would restore the flag — never runs. Install the hook
before removing the app, not after:

```sh
ssh root@<tv-ip> 'cat > /var/lib/webosbrew/init.d/10-devmode-flag <<"EOF"
#!/bin/sh
# SAM only checks that this path exists; keep it present across boots.
mkdir -p /var/luna/preferences/devmode_enabled
chmod 755 /var/luna/preferences/devmode_enabled
EOF
chmod 755 /var/lib/webosbrew/init.d/10-devmode-flag'
```

Then uninstall it. The page's `?stage=devmode` calls
`luna://com.webos.appInstallService/remove` with
`{"id":"com.palmdts.devmode","subscribe":false}`; the same call works from a
root shell. Note that `/dev/remove`, used by the original write-up, does not
exist on every build, and `ares-install -r` uses that dead path.

Reboot and re-verify stage 4 afterwards.

## If a boot comes up without root

Symptoms: ports 22, 23 and 9922 all refuse connections while the TV itself
works and SSAP (`wss://<tv-ip>:3001`) still answers.

`ares-launch` will not help — it talks to the Dev Mode sshd on 9922. SSAP
does not need Developer Mode, only a one-time pairing prompt on the TV, which
is what upstream [manifestbro](https://github.com/slatinsky/manifestbro) uses
to launch the page. With the page up again:

1. `?stage=recover` — recreates `devmode_enabled` and the flags, then
   restarts SAM detached so it rescans `/media/developer`.
2. `?stage=install` — if HBC dropped out of SAM's app list, reinstalling
   re-registers it with `appinstalld`.
3. Reboot, then repeat stage 4.

Keep the SSAP client key: reusing it skips the pairing prompt next time.

## Cleanup

Once persistence is confirmed, remove the exploit leftovers — keep the HBC
app/service directories and `/var/lib/webosbrew/`:

```sh
ssh root@<tv-ip> 'rm -f /media/internal/downloads/{*.manifest.json,*.service,probe.sh,install-hbchannel.sh,rootssh.sh,recover.sh,autoroot.sh,hbchannel.ipk,authorized_keys,*.log,*result*}'
```

## Credits

- [SlopBro](https://github.com/throwaway96/slopbro) (throwaway96, AGPL v3+)
  for `autoroot.sh` and the issue #73 route discussion.
- [manifestbro](https://github.com/slatinsky/manifestbro) for the packaged
  form of this route, and for documenting that `Not all manifests were
  loaded` is expected.
- [webosbrew](https://github.com/webosbrew) for Homebrew Channel and the root
  stack this builds on.
