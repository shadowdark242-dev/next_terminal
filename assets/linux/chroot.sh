#!/system/bin/sh
# Next Terminal: start the Alpine Linux environment with real root (chroot).
# Used instead of proot when root is available (KernelSU, Magisk, ...).
# Runs as root through `su`. Arguments: <rootfs> <app linux folder>.

R=$1
BASE=$2
SH=${NT_HOST_SH:-/system/bin/sh}

LD=$(ls "$R"/lib/ld-musl-*.so.1 2>/dev/null | head -n 1)
if [ -z "$LD" ]; then
  echo "Next Terminal: Alpine's loader not found in $R/lib" >&2
  exit 1
fi
# Alpine's busybox, started through its own loader, so the same mount,
# unshare and chroot work on every Android version.
bb() { "$LD" "$R/bin/busybox" "$@"; }

# Run in a private mount namespace: everything mounted below disappears by
# itself when the Linux shell exits, and nothing leaks into Android.
if [ -z "$NT_IN_NAMESPACE" ]; then
  export NT_IN_NAMESPACE=1
  if bb unshare -m --propagation private true 2>/dev/null; then
    exec "$LD" "$R/bin/busybox" unshare -m --propagation private "$SH" "$0" "$@"
  fi
  echo "Next Terminal: private mount namespace not available, mounting globally" >&2
fi

bind() { # <source> <target>
  [ -e "$1" ] || return 0
  mkdir -p "$2"
  bb mountpoint -q "$2" || bb mount --bind "$1" "$2"
}

bind /dev "$R/dev"
bind /dev/pts "$R/dev/pts"
bb mountpoint -q "$R/proc" || bb mount -t proc proc "$R/proc"
bb mountpoint -q "$R/sys" || bb mount -t sysfs sysfs "$R/sys"
mkdir -p "$R/dev/shm" 2>/dev/null
bb mountpoint -q "$R/dev/shm" || bb mount -t tmpfs -o mode=1777 tmpfs "$R/dev/shm"
bind "$BASE/support" "$R/.nt"
if [ -d /storage/emulated/0 ]; then
  chmod 755 "$R/sdcard" 2>/dev/null
  bind /storage/emulated/0 "$R/sdcard"
elif [ -d /data/media/0 ]; then
  chmod 755 "$R/sdcard" 2>/dev/null
  bind /data/media/0 "$R/sdcard"
fi

exec "$LD" "$R/bin/busybox" chroot "$R" /usr/bin/env -i \
  HOME=/root USER=root LOGNAME=root SHELL=/bin/bash LANG=C.UTF-8 \
  TERM="${TERM:-xterm-256color}" COLORTERM=truecolor TMPDIR=/tmp \
  PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
  NT_MODE=chroot \
  /bin/sh /.nt/launch.sh
