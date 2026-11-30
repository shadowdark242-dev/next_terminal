#!/usr/bin/env bash
# Downloads Android builds of proot (and the libraries it needs) from the
# Termux package repository and installs them as native libraries of the app:
#
#   android/app/src/main/jniLibs/<abi>/libproot.so           proot itself
#   android/app/src/main/jniLibs/<abi>/libproot-loader.so    proot's ELF loader
#   android/app/src/main/jniLibs/<abi>/libproot-loader32.so  32-bit loader (64-bit ABIs)
#   android/app/src/main/jniLibs/<abi>/libtalloc.so          dependency
#   android/app/src/main/jniLibs/<abi>/libandroid-shmem.so   dependency
#
# Android only allows executing files from the app's native library folder,
# and only files named lib*.so are packaged there, hence the names. The
# DT_NEEDED entries are rewritten with patchelf to match.
#
# Requirements: bash, curl, ar (binutils), tar, xz, sha256sum, patchelf.
# The resulting files are committed, so this only needs to run to update them.
set -euo pipefail

REPO="https://packages.termux.dev/apt/termux-main"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/android/app/src/main/jniLibs"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

declare -A ABIS=([aarch64]=arm64-v8a [arm]=armeabi-v7a [x86_64]=x86_64)

fetch_deb() { # arch package -> extracts into $WORK/$arch/root
  local arch=$1 pkg=$2 index=$WORK/Packages-$arch
  [[ -f $index ]] || curl -fsSL "$REPO/dists/stable/main/binary-$arch/Packages" -o "$index"
  local entry filename sha
  entry=$(awk -v p="$pkg" '$0=="Package: "p{f=1} f&&/^$/{exit} f' "$index")
  filename=$(sed -n 's/^Filename: //p' <<<"$entry")
  sha=$(sed -n 's/^SHA256: //p' <<<"$entry")
  [[ -n $filename ]] || { echo "package $pkg not found for $arch" >&2; exit 1; }
  echo "  $filename"
  local deb=$WORK/$arch-$pkg.deb
  curl -fsSL "$REPO/$filename" -o "$deb"
  echo "$sha  $deb" | sha256sum -c --quiet -
  mkdir -p "$WORK/$arch/deb-$pkg" "$WORK/$arch/root"
  (cd "$WORK/$arch/deb-$pkg" && ar x "$deb")
  tar -xf "$WORK/$arch/deb-$pkg"/data.tar.* -C "$WORK/$arch/root"
  sed -n 's/^Version: /    version /p' <<<"$entry"
}

for arch in "${!ABIS[@]}"; do
  abi=${ABIS[$arch]}
  echo "$arch -> $abi"
  for pkg in proot libtalloc libandroid-shmem; do fetch_deb "$arch" "$pkg"; done
  usr="$WORK/$arch/root/data/data/com.termux/files/usr"
  dest="$OUT/$abi"
  mkdir -p "$dest"
  install -m 755 "$usr/bin/proot" "$dest/libproot.so"
  install -m 755 "$usr/libexec/proot/loader" "$dest/libproot-loader.so"
  if [[ -f $usr/libexec/proot/loader32 ]]; then
    install -m 755 "$usr/libexec/proot/loader32" "$dest/libproot-loader32.so"
  fi
  install -m 755 "$(readlink -f "$usr/lib/libtalloc.so.2")" "$dest/libtalloc.so"
  install -m 755 "$(readlink -f "$usr/lib/libandroid-shmem.so")" "$dest/libandroid-shmem.so"

  # Point the binaries at the renamed libraries and drop Termux's RUNPATH.
  for f in "$dest/libproot.so" "$dest/libtalloc.so" "$dest/libandroid-shmem.so"; do
    for needed in $(patchelf --print-needed "$f"); do
      case $needed in
        libtalloc.so.*) patchelf --replace-needed "$needed" libtalloc.so "$f" ;;
      esac
    done
    patchelf --remove-rpath "$f" || true
  done
  patchelf --set-soname libtalloc.so "$dest/libtalloc.so"
done

echo "Done. Files in $OUT"
