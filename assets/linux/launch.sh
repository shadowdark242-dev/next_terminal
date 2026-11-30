#!/bin/sh
# Next Terminal: entry point of every Alpine Linux tab (inside proot or chroot).
# Set the tab title right away; this also tells the app that Linux is alive.
printf '\033]0;Linux (Alpine)\007'

# Install the helper files the app keeps in /.nt (pkg, profile, setup).
mkdir -p /usr/local/bin /usr/local/lib/next-terminal /etc/profile.d /root
cp /.nt/pkg /usr/local/bin/pkg && chmod 755 /usr/local/bin/pkg
cp /.nt/profile.sh /etc/profile.d/00-next-terminal.sh
cp /.nt/setup.sh /usr/local/lib/next-terminal/setup.sh
cp /.nt/resolv.conf /etc/resolv.conf 2>/dev/null
cp /.nt/hosts /etc/hosts 2>/dev/null

if [ ! -f /var/lib/next-terminal/setup-done ]; then
  /bin/sh /usr/local/lib/next-terminal/setup.sh
fi
cd "$HOME" 2>/dev/null || cd /
if [ -x /bin/bash ]; then
  exec /bin/bash -l
fi
exec /bin/sh -l
