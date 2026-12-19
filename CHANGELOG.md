# Changelog

## 1.0.7

- Pasting a large amount of text no longer freezes the window. Input is now
  written to the shell from a background isolate, so a program that reads
  slowly (Codex, Claude Code redrawing per character) cannot block the UI.
  Writes on Linux and Android also retry until every byte is accepted.

## 1.0.6

- Windows: optional **pass-through console** (Settings, off by default). The
  pseudo console hands the program's output to the terminal unchanged instead
  of redrawing it from ConPTY's own screen, which is what lets scrollback work
  for Codex. Falls back to the normal mode if the system refuses it; the Log
  says which mode a tab uses.

## 1.0.5

- Windows: clicks are sent to programs that did not ask for mouse reports
  (Codex expands its lists on click through the console API, which ConPTY only
  receives as mouse sequences). Can be turned off in Settings.

## 1.0.4

- Scrollback: clearing the screen (`CSI 2 J`) and scrolling the whole screen
  (`CSI S`) now move lines into the history like VTE, iTerm2 and Windows
  Terminal do. Programs that repaint the screen this way (Claude Code, Codex
  on Windows) no longer lose everything that scrolled off.
- ⋮ menu → **Settings**: scrollback limit (500 to 100,000 lines, default
  10,000), applied to open tabs immediately.
- The Log shows which control sequences a program used (clear screen, scroll
  regions, alternate screen) and how much history a tab holds.

## 1.0.3

The Log now also shows the last keyboard events and the last text sent to the
shell, to track down typing glitches.

## 1.0.2

Fixes text input on Windows (the engine refused the input connection); removes
the Report bug menu item.

## 1.0.1

Terminal compatibility with Claude Code and other CLI programs, input fixes,
Log in the ⋮ menu. See the list below.

## 1.0.0

First version.

- Native terminal for Windows, Linux and Android built with Flutter.
- Saved commands sidebar: run, insert, edit, reorder, delete, search.
- Recent commands detected automatically from what you run.
- Tabs and switchable shells (PowerShell 7, Windows PowerShell, cmd, Git Bash,
  WSL, any shell from `/etc/shells`, Android `sh`).
- Phone layout with a commands drawer and an extra-keys row.
- Keyboard shortcuts for tabs, copy/paste, zoom and the sidebar.
- Android: storage access with `~/storage` links, internet permission,
  paste key, ⋮ menu, command menu button and swipe-to-delete with undo.
- Fixed: long-press on a sidebar command did nothing on touch screens.
- Fixed: characters were doubled when typing fast.
- Fixed: Backspace on Android soft keyboards.
- Android: Termux-like Linux environment (Alpine Linux via proot) with
  `pkg install`, "install missing command?" prompts and `~/storage` links.
- Android: root mode — with root (KernelSU/Magisk) Linux runs in a real
  chroot in a private mount namespace instead of proot.
- Fixed: PTY children inherited the app's blocked signals and descriptors.
- Android: sessions keep running in the background with a Termux-style
  notification (Exit, Acquire/Release wakelock); Back moves the app to the
  background instead of closing sessions.
- Script files (.bat, .cmd, .ps1, .sh) in the sidebar on Windows and Linux,
  run in the current tab with the right syntax for its shell.
- Icon colors for saved commands: palettes plus a custom color picker.
- About dialog with the build number; the app explains when the background
  notification cannot be shown.
- Tapping a command now types it into the prompt instead of running it.
- GitHub Actions builds for all three platforms and releases on `v*` tags.
- Terminal compatibility for CLI programs such as Claude Code: answers
  background/foreground colour, terminal version, keyboard protocol, mode and
  cursor position queries; no longer prints the payload of graphics (APC) and
  device (DCS) control strings; `CSI > 4;2 m` is no longer taken for underline;
  focus reports are sent to programs that ask for them.
- Fixed: cursor position reports were off by one.
- Fixed: on desktop, typing could stop after the platform dropped the text
  input connection; it now reconnects and the pressed key is not lost.
- Fixed: lines typed into full-screen programs (Claude Code, vim) were added to
  Recent commands.
- ⋮ menu: **Log** (app errors, input diagnostics, tab state; Copy to share it).
- Fixed: keys could stop working (menus in Claude Code did not react) when the
  platform left an IME composition open; a stale composition is now dropped and
  logged.
- Fixed: Shift+arrows were sent as Ctrl+arrows, Alt+Enter lost its ESC prefix;
  Shift+Enter now inserts a new line in Claude Code (CSI u when the program
  enables a keyboard protocol, ESC CR otherwise).
- Fixed: large pastes could lose characters or block the window; input is now
  written to the pseudo terminal in small pieces and Windows writes are looped
  until everything is accepted.
- Fixed: on Windows the text input connection was refused by the engine
  ("Could not set client, view ID is null"), so typed text did not arrive.
