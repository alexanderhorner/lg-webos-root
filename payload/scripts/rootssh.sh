#!/bin/sh
# Installs the root SSH key and enables webosbrew's sshd at boot.
#
# The key is not committed: the page downloads payload/keys/authorized_keys
# (one public key per line, your own) next to this script, and this copies it
# into place. Telnet is deliberately left enabled here - disabling it is a
# separate, deliberate step once SSH has been proven across a reboot.
R=/media/internal/downloads/sshkey-result
SRC=/media/internal/downloads/authorized_keys
{
  date; echo
  if [ -s "$SRC" ]; then
    mkdir -p /home/root/.ssh
    chmod 700 /home/root/.ssh
    cp "$SRC" /home/root/.ssh/authorized_keys
    chmod 600 /home/root/.ssh/authorized_keys
    echo "installed $(wc -l < /home/root/.ssh/authorized_keys) key(s)"
  else
    echo "FAILED: no key at $SRC"
    echo "put your public key in payload/keys/authorized_keys and re-run"
  fi
  touch /var/luna/preferences/webosbrew_sshd_enabled
  echo '--- result ---'
  ls -l /home/root/.ssh/authorized_keys /var/luna/preferences/webosbrew_sshd_enabled 2>&1
} > "$R" 2>&1
chmod 644 "$R"
