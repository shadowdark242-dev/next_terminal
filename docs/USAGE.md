# Using Next Terminal

## Layout

```
┌───────────────────────┬────────────────────────────────────────┐
│ 🔍 Search commands     │ ☰  [ bash ✕ ] [ PowerShell ✕ ]   +  ▾ │
│ SAVED COMMANDS      +  │                                        │
│   git status           │  user@host ~ % git status              │
│   docker ps            │  On branch main                        │
│ RECENT COMMANDS     🗑 │  ...                                   │
│   npm run build        │                                        │
│ ⊕ Add New Command      │                                        │
└───────────────────────┴────────────────────────────────────────┘
```

- **Left:** saved and recent commands. Drag the divider to resize it,
  `Ctrl+B` or the ☰ button hides it.
- **Right:** terminal tabs. `+` opens a tab with the default shell, `▾` lets
  you open a tab with another shell or change the default.

## Saved commands

| Do this | Result |
| --- | --- |
| Click a command | Types it into the prompt of the current tab (press Enter to run) |
| Right-click / long-press / ⋮ button | Run, insert without running, copy, edit, move, delete |
| Swipe left (phone) | Delete, with *Undo* |
| **Add New Command** or `+` | Opens the editor |
| Select text in the terminal and press `Ctrl+Shift+S` | Saves the selection as a command |

In the editor:

- **Command** — exactly what is typed into the shell. Multi-line snippets are
  allowed; they are sent as a single paste.
- **Name** — optional label shown instead of the command.
- **Icon color** — tap the round button at the top right of the editor, then
  pick from the Default, Pastel, Neon or Earth palettes,
  or choose *Custom* to set hue, saturation and brightness or type a hex
  color. The crossed-out swatch resets it to the theme color.
- **Run on tap** — off by default: clicking only types the command so you
  can edit it before pressing Enter. When on, the command runs right away and
  shows a ▶ mark. *Run* is always available in the command's menu.

## Script files (Windows, Linux)

In the editor choose **Script file** instead of **Command**, then pick a file
with the folder button (or type its path; `~` is allowed). Supported:
`.bat`, `.cmd`, `.ps1` and `.sh` on Windows, `.sh`, `.bash`, `.zsh` (or any
script with a `#!` line) on Linux.

Clicking the item runs the script **in the current tab**. The command typed
for you depends on the tab's shell:

| Tab shell | `.bat` / `.cmd` | `.ps1` | `.sh` |
| --- | --- | --- | --- |
| Command Prompt | `call "file"` | `powershell -ExecutionPolicy Bypass -File "file"` | `bash "file"` |
| PowerShell | `& 'file'` | `& 'file'` (execution policy relaxed for this session) | `bash 'file'` |
| Git Bash / WSL | — | — | the `#!` interpreter, or `sh`, with `/c/…` or `/mnt/c/…` paths |
| Linux shells | — | — | the `#!` interpreter, or `sh` |

With **Run in the script's folder** (on by default) the script starts in
its own folder and the tab returns to where it was afterwards (`pushd`/`popd`,
`Push-Location`/`Pop-Location`, or a subshell).

Only a script that explicitly opens a new window (for example `start` in a
`.bat` file) creates one; everything else stays in the tab.

## Log and bug reports

Open the ⋮ menu (top right) and choose **Log** to see what the app recorded in
this run: errors, the state of the current tab (screen modes, size, how many
chunks of output and keystrokes were exchanged) and whether the keyboard
connection was lost. **Report bug** (in the menu and in the log window) asks
what went wrong, copies a report to the clipboard and opens a new GitHub issue
where you paste it. The report can include the last few KB the shell printed
and you typed, which is what is needed to fix terminal problems; untick the box
if that text is private. Nothing is sent anywhere automatically.

## Recent commands

Whatever you submit in a terminal (by typing, with tab completion, with the
↑ key or from the sidebar) is added to *Recent commands*, newest first,
without duplicates, up to 300 entries. Right-click an entry to save it
permanently or to remove it. The 🗑 button clears the list.

Input typed inside full-screen programs (vim, htop, less, …) is not recorded.

## Shells

| Platform | Detected shells |
| --- | --- |
| Windows | PowerShell 7 (`pwsh`), Windows PowerShell, Command Prompt, Git Bash, WSL |
| Linux | `$SHELL` and every interactive shell listed in `/etc/shells` |
| Android | Linux (Alpine, default) and the Android shell `/system/bin/sh` |

Only shells that are actually installed are shown. The default shell is
remembered.

New tabs start in your home folder (`%USERPROFILE%` on Windows, `$HOME` on
Linux). When a shell exits, press Enter in the tab to restart it.

## Keyboard shortcuts

| Action | Shortcut |
| --- | --- |
| New tab | `Ctrl+Shift+T` |
| Close tab | `Ctrl+Shift+W` (middle-click a tab also works) |
| Next / previous tab | `Ctrl+Tab` / `Ctrl+Shift+Tab` |
| Copy | `Ctrl+Shift+C`, or `Ctrl+C` while text is selected |
| Paste | `Ctrl+Shift+V` (also `Ctrl+V` on Windows) |
| Save selection as command | `Ctrl+Shift+S` |
| Clear screen and scrollback | `Ctrl+Shift+K` |
| Toggle sidebar | `Ctrl+B` |
| Bigger / smaller text | `Ctrl+=` / `Ctrl+-` |

`Ctrl+C` without a selection is sent to the shell as usual (interrupt).

## Android

- **Background sessions.** While a tab is open, a notification shows
  "Next Terminal — N sessions", like Termux. Sessions (and servers started in
  them) keep running when you leave the app; *Back* only moves the app to the
  background. Notification buttons: **Exit** closes all sessions and the app,
  **Acquire wakelock** keeps the CPU and Wi-Fi awake while the screen is off
  (tap **Release wakelock** to undo). Tap the notification to return.
- Tap the terminal to show the keyboard. The extra-keys row gives you `ESC`,
  `TAB`, `CTRL`, `^C`, arrows, `HOME`, `END` and common symbols.
- `CTRL` is sticky: tap it, then a letter (for example `CTRL` then `d` sends
  Ctrl+D).
- Open the commands drawer with ☰ (top left). Running a command closes it.
  Each command has a ⋮ button (or long-press it) for insert, edit, move and
  delete; swipe left to delete quickly.
- Paste with the 📋 key in the extra-keys row or from the ⋮ menu (top right).
  Long-press text in the terminal to select it, then use ⋮ → *Copy selection*.
- **File access:** on first launch the app offers to enable "All files
  access". Once allowed, shared storage is linked into the home folder like
  in Termux: `~/storage/shared`, `~/storage/downloads`, `~/storage/dcim`, … .
  You can grant it later from ⋮ → *Allow file access*.

## Linux environment (Android)

The default tab on Android is **Linux (Alpine)**, a real Linux user space that
runs on top of Android with [proot](https://github.com/termux/proot), the
same tool Termux's `proot-distro` uses. No root is needed.

**Root or proot.** If the phone is rooted (KernelSU, Magisk, …) and Next
Terminal is allowed to use root, Linux runs in a real `chroot`: full speed,
no ptrace, works on kernels where proot is broken. Mounts live in a private
mount namespace and disappear when the tab closes. KernelSU does not show a
prompt: allow *Next Terminal* in KernelSU Manager → Superuser, then open a
new Linux tab. Without root, proot is used. The tab prints which mode it uses.

**First start.** The first Linux tab downloads Alpine Linux's mini root file
system (about 4 MB, checked with SHA-256), unpacks it, then installs `bash`,
completion and a few basics (about 10 MB more). This happens once; an internet
connection is needed. If it fails, press Enter in the tab to try again.

**Installing software** works like Termux:

| Command | Does |
| --- | --- |
| `pkg install python` | Install packages. Command names work too (`python` → `python3`, `pip` → `py3-pip`, `ssh` → `openssh-client-default`) |
| `pkg uninstall <name>` | Remove packages |
| `pkg search <text>` | Search packages |
| `pkg update` / `pkg upgrade` | Refresh the index / upgrade everything |
| `pkg list-installed` | Installed packages |
| `apk ...` | Alpine's own package manager, always available |

Run a command that is not installed (for example `htop`) and the terminal
prints the package that provides it and asks *Install it now? [Y/n]*.

`pip install` is allowed (`PIP_BREAK_SYSTEM_PACKAGES=1`), as in Termux.

**Files.** Your Linux home folder is `/root`. After allowing file access
(⋮ → *Allow file access*) the phone's storage is at `/sdcard` and linked as
`~/storage/shared`, `~/storage/downloads`, `~/storage/dcim`, ….

**Limits.** proot is not a virtual machine: you are "root" only inside the
environment, there is no systemd, and programs that need real kernel features
(mounting, raw sockets for `ping` on some phones, kernel modules, Docker)
do not work. Everything else in Alpine's ~28 000 packages generally does.

**Reset.** ⋮ → *Reset Linux environment* deletes the environment and all
installed packages; it is downloaded again on the next Linux tab.

**Android shell.** The ▾ button next to `+` opens a tab with the plain
Android shell (`/system/bin/sh`, toybox): `ls`, `cat`, `getprop`, `logcat`
and the like. Its home folder is the app's private folder.

## Where data is stored

Saved commands, history and settings are stored with the platform's standard
preferences store:

| Platform | Location |
| --- | --- |
| Windows | `%APPDATA%\dev.nextterminal\next_terminal\shared_preferences.json` |
| Linux | `~/.local/share/dev.nextterminal.next_terminal/shared_preferences.json` |
| Android | App private storage (cleared when the app is uninstalled) |
