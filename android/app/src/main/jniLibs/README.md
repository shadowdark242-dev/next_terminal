# Prebuilt proot for Android

These files are Android builds from the [Termux](https://termux.dev) package
repository, renamed to `lib*.so` so Android installs them into the app's
native library folder (the only place apps may execute files from):

| File | Termux package | License | Source |
| --- | --- | --- | --- |
| `libproot.so`, `libproot-loader*.so` | `proot` 5.1.107.102 | GPL-2.0 | <https://github.com/termux/proot> |
| `libtalloc.so` | `libtalloc` 2.5.0 | LGPL-3.0 | <https://talloc.samba.org> |
| `libandroid-shmem.so` | `libandroid-shmem` 0.7 | BSD-3-Clause | <https://github.com/termux/libandroid-shmem> |

Build recipes: <https://github.com/termux/termux-packages>.

They are produced by [`scripts/fetch_proot.sh`](../../../../../scripts/fetch_proot.sh),
which downloads the packages, verifies their SHA-256 from the repository index
and fixes up library names with `patchelf`. Run it again to update.
