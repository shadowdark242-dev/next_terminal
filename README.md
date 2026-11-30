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
native app that **hosts the real shell inside its own window**: commands run
right there, in the tab you are looking at, and no extra console windows are
opened. Next to the terminal there is a panel with the commands you
use all the time, so they are one click away.

## Features

- **Real shell, native window.** Uses a pseudo terminal (ConPTY on Windows,
  `forkpty` on Linux and Android), so interactive programs, colors, `vim`,
  `htop`, `ssh`, `git` prompts and so on behave like in any good terminal.
- **Saved commands sidebar.** Click to run, or mark a command as "insert only"
  to type it without pressing Enter so you can edit it first. Give commands
  friendly names, reorder, edit and delete them.
- **Recent commands.** Every command you submit is picked up automatically
  (including tab completion and history recall) and listed newest first. Save
  any of them with one click.
- **Search** across saved and recent commands.
- **Switchable shells.** Windows: PowerShell 7, Windows PowerShell, Command
  Prompt, Git Bash and WSL (whatever is installed). Linux: every shell from
  `/etc/shells`. Choose a default or open a tab with a specific shell.
- **Tabs**, adjustable font size, resizable/collapsible sidebar.
- **Phone friendly.** On narrow screens the sidebar becomes a drawer and an
  extra-keys row (Esc, Tab, Ctrl, arrows, `|`, `~`, …) appears above the
  keyboard.
- Command icons for common tools (git, docker, npm, python, kubectl, ssh, …).

## Download

Prebuilt binaries are produced by GitHub Actions:

| Platform | File |
| --- | --- |
| Windows 10 1809+ / 11 (x64) | `next-terminal-windows-x64.zip` — unzip and run `next_terminal.exe` |
| Linux (x64, GTK 3) | `next-terminal-linux-x64.tar.gz` — extract and run `bundle/next_terminal` |
| Android 7.0+ | `next-terminal-android-arm64.apk` (most phones), `-armv7.apk` (older phones) or `-universal.apk` |

Tagged versions (`v*`) are published on the
[Releases](../../releases) page. Builds of other commits can be downloaded from
the *Artifacts* section of a run on the [Actions](../../actions) page.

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

## Android notes

Android apps cannot use system-wide package managers, so the app runs the
device's built-in `/system/bin/sh` with the app's private folder as `HOME`.
Built-in tools such as `ls`, `cat`, `ping`, `getprop`, `df`, `top` work; tools
like `git` or `python` are not part of Android. See
[docs/USAGE.md](docs/USAGE.md#android).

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

[MIT](LICENSE). Includes patched copies of
[xterm.dart](https://github.com/TerminalStudio/xterm.dart) and
[flutter_pty](https://github.com/TerminalStudio/flutter_pty) (both MIT) in
[`packages/`](packages).
