#!/bin/sh
# Next Terminal: entry point of every Alpine Linux tab (runs inside proot).
# Set the tab title right away; this also tells the app that proot is alive.
printf '\033]0;Linux (Alpine)\007'
if [ ! -f /var/lib/next-terminal/setup-done ]; then
  /bin/sh /usr/local/lib/next-terminal/setup.sh
fi
cd "$HOME" 2>/dev/null || cd /
if [ -x /bin/bash ]; then
  exec /bin/bash -l
fi
exec /bin/sh -l
