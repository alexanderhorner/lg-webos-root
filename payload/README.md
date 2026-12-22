# Payload

The files from the working runs, with bus names changed to generic
`com.example.*` ones — the names are arbitrary, any unused bus name works.
Host addresses are relative to wherever the page is served.

```
index.html                        the page loaded inside com.webos.app.tinybrowser
manifests/probe.manifest.json     -> probe.service     (com.example.probe)
manifests/probe.service           Exec: scripts/probe.sh
manifests/install.manifest.json   -> install.service   (com.example.install)
manifests/install.service         Exec: scripts/install-hbchannel.sh
manifests/sshkey.manifest.json    -> sshkey.service    (com.example.sshkey)
manifests/sshkey.service          Exec: scripts/rootssh.sh
manifests/recover.manifest.json   -> recover.service   (com.example.recover)
manifests/recover.service         Exec: scripts/recover.sh
scripts/probe.sh                  stage 0: uid, uname, starfish-release, DTB model
scripts/install-hbchannel.sh      root wrapper around SlopBro's autoroot.sh
scripts/rootssh.sh                installs payload/keys/authorized_keys, enables sshd
scripts/recover.sh                re-asserts devmode_enabled + flags, rescans SAM
keys/authorized_keys              your root public key(s) - git-ignored, you create it
root/autoroot.sh                  SlopBro's root installer (fetched, not authored here)
root/hbchannel.ipk                Homebrew Channel package (fetched, not authored here)
```

**One service per manifest.** A manifest declaring two `serviceFiles`
registered only the first service on `43.21.94`; the second never existed.
Upstream manifestbro ships one per manifest for the same reason.

Everything is downloaded flat into `/media/internal/downloads/`, and every
file in that directory is parsed as a manifest on registration, so the reply
always includes `Not all manifests were loaded`. That message is **expected**
— see [rooting.md](../docs/rooting.md#how-it-works). The one that is not
expected is `Skipping already loaded manifest`, which means the
`removeManifestsDir` that precedes `addManifestsDir` did not take effect.

Result files are written to `/media/internal/downloads/` (`probe-result`,
`sshkey-result`, `recover-result`, `install-result.log`), not `/tmp`: on at
least one verified build the `prisoner` account cannot read `/tmp` at all,
and the root `Exec` context does not always share its `/tmp`. See
[boards.md](../docs/boards.md).

`root/` holds the two upstream companions. They are not vendored — fetch
them, and re-fetch rather than editing:

- `autoroot.sh` — [SlopBro](https://github.com/throwaway96/slopbro)'s root
  installer (AGPL v3+, © throwaway96):
  `https://raw.githubusercontent.com/throwaway96/slopbro/master/wwwroot/autoroot.sh`
  (sha256 `16bedff5ee8f8c754e6e302e3251dfc904f6aa7ca71c0b0483f7e5fc6bbb3611`
  as used here; upstream `master` moves).
- `hbchannel.ipk` — Homebrew Channel `0.8.0` from the
  [upstream release](https://github.com/webosbrew/webos-homebrew-channel/releases/download/v0.8.0/org.webosbrew.hbchannel_0.8.0_all.ipk)
  (sha256 `44bbca8e7b86a2491ec3ffed0d469094602b9f965c6dbd05bac5899392bececa`).
  Served as `hbchannel.ipk` because `IPK_SRC` expects that name.

Earlier runs used HBC `0.7.3` and passed `--leave-script` to autoroot. The
flag is dropped on purpose: `--leave-script` suppresses autoroot's protective
rename of a `start-devmode.sh` that fails its signature check, which on some
boards is what keeps `devmode.sh` from running `rm -rf /media/developer`.
Neither verified board has that file, so the flag was only ever insurance.

## Serving

```sh
cd payload && python3 -m http.server 18080 --bind 0.0.0.0
```

The page pings `/log?m=…` for every step; a plain static server just 404s
those, which is harmless and still leaves a useful request log.

## Stages

```sh
npx --yes --package @webos-tools/cli ares-launch --device <device> \
  com.webos.app.tinybrowser \
  -p '{"contentTarget":"http://<lan-host>:18080/index.html?stage=<stage>"}'
```

| `?stage=` | Trigger | Effect |
|---|---|---|
| `probe` (default) | `luna://com.example.probe/test` | Runs `probe.sh` as `uid=0`; writes `probe-result`; nothing else |
| `install` | `luna://com.example.install/test` | Runs `install-hbchannel.sh` as `uid=0` → autoroot → HBC |
| `sshkey` | `luna://com.example.sshkey/test` | Installs `keys/authorized_keys` for root, enables sshd at boot |
| `recover` | `luna://com.example.recover/test` | Recreates `devmode_enabled` + flags, restarts SAM detached |
| `persist` | `luna://org.webosbrew.hbchannel.service/registerActivity` | Registers HBC's Activity Manager autostart |
| `devmode` | `luna://com.webos.appInstallService/remove` | Uninstalls `com.palmdts.devmode` |
| `reboot` | `luna://com.webos.service.sleep/shutdown/machineReboot` | Reboots, to prove persistence |

`probe`, `install`, `sshkey` and `recover` download the payload and
re-register the manifests dir first; the others only make their call.

The method name in a trigger (`/test`) is irrelevant — **any** call to the
service name launches its `Exec`. Replies are unreliable: `com.example.x is
not running` and timeouts still mean the `Exec` may have run, and only
`Service does not exist` means registration failed. Judge by the result files
on the TV.

Run the stages in order: `probe` → `install` → `sshkey` → `persist` → reboot
and verify → `devmode` last. Re-running `install` runs autoroot a second
time, which is not part of any tested path.
