#!/bin/sh
# Next Terminal: first start of the Alpine Linux environment.
# Runs once, inside proot, before the first shell starts.

set -u
marker=/var/lib/next-terminal/setup-done

printf '\033[1;34m==>\033[0m Updating package index...\n'
if ! apk update; then
  printf '\033[1;31mCould not reach the Alpine package mirror.\033[0m\n'
  printf 'Check the internet connection. Setup will run again next time.\n'
  exit 1
fi

printf '\033[1;34m==>\033[0m Installing bash and basic tools...\n'
if ! apk add bash bash-completion ncurses-terminfo-base ca-certificates less; then
  printf '\033[1;31mInstalling base packages failed.\033[0m Setup will run again next time.\n'
  exit 1
fi

# Shortcuts to shared storage, like termux-setup-storage.
if [ -d /sdcard ]; then
  mkdir -p /root/storage
  for pair in shared:/sdcard downloads:/sdcard/Download documents:/sdcard/Documents \
              dcim:/sdcard/DCIM pictures:/sdcard/Pictures music:/sdcard/Music \
              movies:/sdcard/Movies; do
    name=${pair%%:*}
    target=${pair#*:}
    [ -e "/root/storage/$name" ] || ln -s "$target" "/root/storage/$name"
  done
fi

mkdir -p "${marker%/*}"
touch "$marker"

cat <<'MSG'

  Welcome to the Alpine Linux environment of Next Terminal!

  Install packages:   pkg install python git nodejs openssh
  Search:             pkg search <text>
  Update everything:  pkg upgrade
  Your phone's files: ~/storage/shared (after allowing file access)

MSG
