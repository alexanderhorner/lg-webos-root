#!/bin/sh
# Re-asserts the flags the root stack needs, for when a boot came up without
# root. Installs nothing; safe to run at any time.
#
# Why this exists: on at least one build (see docs/boards.md) the Dev Mode
# app's session logic deletes /var/luna/preferences/devmode_enabled at boot.
# SAM only checks that the path exists, so without it every app under
# /media/developer - Homebrew Channel included - is unregistered, HBC's boot
# activity never runs, and startup.sh (which holds the init.d hook that
# recreates the flag) never runs either. This script breaks that circle.
R=/media/internal/downloads/recover-result
{
  date; echo
  echo '--- devmode_enabled (SAM only checks that this exists) ---'
  mkdir -p /var/luna/preferences/devmode_enabled
  chmod 755 /var/luna/preferences/devmode_enabled
  ls -ld /var/luna/preferences/devmode_enabled
  echo '--- webosbrew flags ---'
  touch /var/luna/preferences/webosbrew_sshd_enabled
  touch /var/luna/preferences/webosbrew_telnet_disabled
  touch /var/luna/preferences/webosbrew_block_updates
  ls -l /var/luna/preferences/webosbrew_* 2>&1
  echo '--- init.d hooks ---'
  ls -l /var/lib/webosbrew/init.d/ 2>&1
} > "$R" 2>&1
chmod 644 "$R"

# Restart SAM so it rescans /media/developer and re-registers HBC. This tears
# down the process tree this script runs in, so detach it completely.
setsid sh -c 'sleep 2; systemctl restart sam' </dev/null >/dev/null 2>&1 &
