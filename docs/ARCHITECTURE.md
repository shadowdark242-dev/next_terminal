# Architecture

Next Terminal is a single [Flutter](https://flutter.dev) code base for
Windows, Linux and Android.

```
lib/
  main.dart                         App entry point
  src/
    models/saved_command.dart       Saved command data class (JSON)
    services/
      command_store.dart            Saved commands, history, settings (shared_preferences)
      shells.dart                   Detects installed shells per platform
      linux_env.dart                Alpine + proot environment on Android
      android_storage.dart          Storage permission and ~/storage links
    terminal/
      terminal_session.dart         One tab: PTY process + terminal emulator
      command_line_tracker.dart     Detects submitted commands for "Recent"
    ui/
      home_page.dart                Window layout, tabs, shortcuts, context menu
      sidebar.dart                  Saved / recent commands panel
      command_editor.dart           Add / edit command dialog
      extra_keys_bar.dart           Esc/Tab/Ctrl/arrows row for phones
      command_icons.dart            Icon per program name
      app_theme.dart                Colors, terminal palette, fonts
packages/
  xterm/                            Terminal emulator widget (patched, see below)
  flutter_pty/                      Pseudo terminal FFI plugin (patched, see below)
```

## How a command runs

1. `TerminalSession.start()` launches the selected shell inside a pseudo
   terminal with `flutter_pty`: **ConPTY** on Windows, **forkpty** on Linux
   and Android. The shell runs as a child process of the app; no console
   window is created.
2. Bytes from the PTY are decoded as UTF-8 and written into the `xterm`
   `Terminal`, which parses escape sequences and renders the screen in the
   `TerminalView` widget.
3. Keys typed in the view come back through `Terminal.onOutput` and are
   written to the PTY.
4. Clicking a sidebar command calls `TerminalSession.run()`, which feeds the
   text plus Enter through the same input path as the keyboard.

## Linux environment on Android

`LinuxEnvironment` turns Android into a Termux-like Linux:

1. **proot** binaries from Termux live in `android/app/src/main/jniLibs/<abi>/`
   as `libproot.so`, `libproot-loader.so`, `libtalloc.so`, … Android only
   allows apps to execute files from their native library folder, and only
   `lib*.so` files are installed there (`useLegacyPackaging = true` makes
   Android extract them). `scripts/fetch_proot.sh` downloads and prepares them.
2. On the first Linux tab, `ShellProfile.prepare` downloads Alpine's
   `latest-releases.yaml`, picks the mini root file system for the CPU,
   verifies its SHA-256 and unpacks it with `package:archive` into
   `files/linux/alpine` (symlinks preserved, permissions set via libc `chmod`
   through FFI, hard links copied).
3. Helper files from `assets/linux/` are written into the root file system on
   every start: `pkg` (Termux-style front end for `apk`), a profile script
   with the prompt and `command_not_found_handle`, and `setup.sh`/`launch.sh`.
4. Like Termux, the app targets **API 28** (`targetSdk = 28`): Android does
   not let apps targeting API 29+ execute files from their own data folder,
   which a Linux user space needs. The proot options follow
   [proot-distro](https://github.com/termux/proot-distro)
   (`--link2symlink`, `--sysvipc`, `--kernel-release`, `/dev/fd` binds,
   `PROOT_L2S_DIR`). If a Linux tab does not reach its shell within 15 s,
   `LinuxEnvironment.diagnose` probes proot and prints a report (also
   available from ⋮ → *Linux diagnostics*).
5. **Root mode.** Before each start `checkRoot()` runs `su -c id -u`. With
   root, the tab runs `su -c chroot.sh <rootfs> <base>` instead of proot:
   the script re-executes itself in a private mount namespace
   (`busybox unshare -m`, Alpine's busybox started through its musl loader),
   bind-mounts `/dev`, `/dev/pts`, `/proc`, `/sys`, `/dev/shm`, the support
   folder at `/.nt` and shared storage at `/sdcard`, then `chroot`s into
   Alpine. *Reset* unmounts anything left below the root file system and
   deletes it as root.
6. Helper files are staged in `<base>/support` and installed by `launch.sh`
   from `/.nt` inside Linux, so they can be updated even when root owns the
   root file system.
7. The tab runs `libproot.so --link2symlink --root-id --rootfs=… --bind=…
   /bin/sh launch.sh` with `PROOT_LOADER` pointing at the loader in the native
   library folder, so every program inside is loaded by proot's loader rather
   than executed directly from app storage. On the first start `launch.sh`
   runs `setup.sh` (`apk update`, install `bash`), then `exec bash -l`.

## Background sessions on Android

Terminal sessions live in Dart, so the Flutter engine must outlive the
activity. `NextTerminalApp` creates the engine once per process and puts it
in `FlutterEngineCache`; `MainActivity` only attaches to it and never
destroys it. `TerminalService` is a foreground service that keeps the
process alive while sessions exist and shows the Termux-style notification
(*N sessions*, *Exit*, *Acquire/Release wakelock* with a partial wake lock
and a Wi-Fi lock). Dart reports the session count over the
`next_terminal/android` channel (`AppChannel.kt`); *Exit* calls back into
Dart (`exitRequested`), which closes the sessions and finishes the task.

## Recent command detection

Re-implementing every shell's line editor is not practical, so
`CommandLineTracker` remembers the cursor position when the user starts typing
a line. Shortly after Enter it reads what the shell actually echoed on screen
from that position (following wrapped lines). This picks up tab completion,
history recall and edits made with the arrow keys. Input in the alternate
screen (full-screen programs) is ignored.

## Vendored packages

Both packages are MIT licensed and kept close to upstream; changes are marked
with `next_terminal patch` comments.

- **xterm 4.0.0** — text input now uses Flutter's delta model. Upstream
  diffed whole editing states and reset the platform after each key, which
  doubled characters when typing fast.
- **flutter_pty 0.4.2** — on Windows, the command line, environment and
  working directory are converted from UTF-8 properly (non-ASCII user names
  and paths work), `argv[0]` is no longer duplicated and arguments are quoted
  correctly. Dart FFI calls updated.

## Persistence

`CommandStore` keeps everything in `shared_preferences` as JSON (saved
commands) and a string list (history). It is a `ChangeNotifier`; the sidebar
listens to it.
