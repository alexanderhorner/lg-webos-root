#!/bin/sh
{
  date
  id
  SCRIPT_DIR=/media/internal/downloads IPK_SRC=/media/internal/downloads/hbchannel.ipk
  export SCRIPT_DIR IPK_SRC
  # No --leave-script: let autoroot rename a start-devmode.sh that fails its
  # signature check, instead of leaving one that can wipe /media/developer.
  /bin/sh /media/internal/downloads/autoroot.sh --curl-insecure
  rc=$?
  echo "autoroot rc=$rc"
  id
} > /media/internal/downloads/install-result.log 2>&1
chmod 644 /media/internal/downloads/install-result.log
