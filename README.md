<p align="center">
  <img src="assets/icon/icon.png" width="96" alt="Next Terminal icon">
</p>

<h1 align="center">Next Terminal</h1>

<p align="center">
  A modern terminal for <b>Windows</b>, <b>Linux</b> and <b>Android</b> with a
  sidebar of saved and recent commands.
</p>

![Next Terminal on Linux](docs/images/screenshot.png)

## Why

Classic `cmd.exe` and phone terminals feel stuck in the past. Next Terminal is a
native app that **hosts the real shell inside its own window**: the commands
and scripts you run work right there, in the tab you are looking at. Next to
the terminal there is a panel with the commands and scripts you use all the
time, so they are one click away.

A separate window only appears when a program explicitly asks for one, for
example `start` inside a `.bat` file or a script that launches
`gnome-terminal`; those open the system's own terminal window, as they would
from any other terminal.

## Features

- **Real shell, native window.** Uses a pseudo terminal (ConPTY on Windows,
  `forkpty` on Linux and Android), so interactive programs, colors, `vim`,
  `htop`, `ssh`, `git` prompts and so on behave like in any good terminal.
- **Saved commands sidebar.** Click to type a command into the prompt, edit it
  if needed and press Enter, or mark it "run on tap". Give commands
  friendly names and icon colors (palettes or any custom color), reorder,
  edit and delete them (⋮ menu, long-press or swipe left, with *Undo*).
- **Script files in the sidebar** (Windows, Linux). Add `.bat`, `.cmd`,
  `.ps1` or `.sh` files with a file picker; clicking one runs it in the
  current tab, with the right syntax for that tab's shell (cmd, PowerShell,
  Git Bash, WSL, bash, …), optionally from the script's own folder.
- **Recent commands.** Every command you submit is picked up automatically
  (including tab completion and history recall) and listed newest first. Save
  any of them with one click.
- **Search** across saved and recent commands.
- **Switchable shells.** Windows: PowerShell 7, Windows PowerShell, Command
  Prompt, Git Bash and WSL (whatever is installed). Linux: every shell from
  `/etc/shells`. Choose a default or open a tab with a specific shell.
- **Tabs**, adjustable font size, resizable/collapsible sidebar.
- **Linux on Android.** Alpine Linux with a Termux-style `pkg` command,
  "command not found → install it?" prompts and `~/storage` links. Runs in a
  real `chroot` on rooted phones (KernelSU, Magisk) and through proot
  otherwise.
- **Background sessions on Android.** Like Termux: a notification shows the
  running sessions with *Exit* and *Acquire wakelock* buttons, and servers
  keep running when you leave the app.
- **Phone friendly.** On narrow screens the sidebar becomes a drawer and an
  extra-keys row (Esc, Tab, Ctrl, arrows, `|`, `~`, …) appears above the
  keyboard.
- Command icons for common tools (git, docker, npm, python, kubectl, ssh, …).

## Download

Binaries are built by GitHub Actions
([`.github/workflows/build.yml`](.github/workflows/build.yml)): run the
*Build* workflow manually, or push a `v*` tag to publish a release.

| Platform | File |
| --- | --- |
| Windows 10 1809+ / 11 (x64) | `next-terminal-windows-x64.zip` — unzip and run `next_terminal.exe` |
| Linux (x64, GTK 3) | `next-terminal-linux-x64.tar.gz` — extract and run `bundle/next_terminal` |
| Android 7.0+ | `next-terminal-android-arm64.apk` (most phones), `-armv7.apk` (older phones) or `-universal.apk` |

Tagged versions (`v*`) appear on the [Releases](../../releases) page; other
builds are in the *Artifacts* section of a run on the [Actions](../../actions)
page.

## Keyboard shortcuts

| Action | Shortcut |
| --- | --- |
| New tab | `Ctrl+Shift+T` |
| Close tab | `Ctrl+Shift+W` |
| Next / previous tab | `Ctrl+Tab` / `Ctrl+Shift+Tab` |
| Copy | `Ctrl+Shift+C`, or `Ctrl+C` while text is selected |
| Paste | `Ctrl+Shift+V` (also `Ctrl+V` on Windows) |
| Save selection as command | `Ctrl+Shift+S` |
| Clear the screen | `Ctrl+Shift+K` |
| Toggle sidebar | `Ctrl+B` |
| Font size | `Ctrl+=` / `Ctrl+-` |

Right-click the terminal for Copy / Paste / Clear. Right-click (or long-press)
a command in the sidebar for more actions. See [docs/USAGE.md](docs/USAGE.md).

## Linux on Android (like Termux)

On Android the default tab is a full **Alpine Linux** environment. On a rooted
phone it runs in a real `chroot` (allow *Next Terminal* in your root manager;
KernelSU: Superuser list); without root it runs through
[proot](https://github.com/termux/proot). The first Linux tab downloads Alpine
(about 4 MB) and installs `bash`; after that:

```sh
pkg install python git nodejs openssh   # "python" is mapped to python3, etc.
pkg search <text>
pkg upgrade
pip install requests                    # works like in Termux
```

Type a command that is not installed and the terminal tells you which package
provides it and offers to install it. Phone files are under `~/storage` once
file access is allowed. The plain Android shell (`/system/bin/sh`) is still
available from the ▾ menu.

Sessions keep running in the background: the notification shows how many are
open, **Exit** closes them all and **Acquire wakelock** keeps the phone awake
for servers. *Back* only moves the app to the background. Details:
[docs/USAGE.md](docs/USAGE.md#linux-environment-android).

## Building from source

Requires Flutter 3.50 or newer. Short version:

```bash
flutter pub get
flutter run -d windows   # or: -d linux, or a connected Android device
```

Full instructions, including Linux packages, APK signing and the CI pipeline,
are in [docs/BUILDING.md](docs/BUILDING.md). The code structure is described in
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## License

[MIT](LICENSE). The Android app bundles prebuilt proot (GPL-2.0), talloc
(LGPL-3.0) and libandroid-shmem (BSD) from Termux; see
[android/app/src/main/jniLibs/README.md](android/app/src/main/jniLibs/README.md).
Includes patched copies of
[xterm.dart](https://github.com/TerminalStudio/xterm.dart) and
[flutter_pty](https://github.com/TerminalStudio/flutter_pty) (both MIT) in
[`packages/`](packages).
