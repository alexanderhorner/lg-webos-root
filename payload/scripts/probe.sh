#!/bin/sh
# Writes into /media/internal/downloads rather than /tmp: on some builds the
# hub-spawned service has a private /tmp, and the Dev Mode shell cannot read
# /tmp at all (uid prisoner gets EACCES on the directory itself).
{
  date
  id
  uname -a
  echo '--- starfish ---'
  cat /etc/starfish-release 2>/dev/null
  echo '--- device-tree model ---'
  cat /proc/device-tree/model 2>/dev/null; echo
} > /media/internal/downloads/probe-result 2>&1
chmod 644 /media/internal/downloads/probe-result
