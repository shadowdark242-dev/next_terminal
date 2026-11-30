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
- **Run on tap** — off by default: clicking only types the command so you
  can edit it before pressing Enter. When on, the command runs right away and
  shows a ▶ mark. *Run* is always available in the command's menu.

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
| Android | `/system/bin/sh` |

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
- The shell is the device's `/system/bin/sh` (toybox). `HOME` is the app's
  private folder, so you can create and edit files there. Access to other
  folders is limited by Android's sandbox.
- Programs that are not part of Android (git, python, node, apt, …) are not
  available. Commands like `ls`, `cd`, `cat`, `ping`, `ip`, `getprop`, `df`,
  `top`, `ps`, `logcat` (own app only) work.

## Where data is stored

Saved commands, history and settings are stored with the platform's standard
preferences store:

| Platform | Location |
| --- | --- |
| Windows | `%APPDATA%\dev.nextterminal\next_terminal\shared_preferences.json` |
| Linux | `~/.local/share/dev.nextterminal.next_terminal/shared_preferences.json` |
| Android | App private storage (cleared when the app is uninstalled) |
