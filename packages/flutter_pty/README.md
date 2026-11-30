# flutter_pty (vendored)

Vendored copy of [`flutter_pty` 0.4.2](https://pub.dev/packages/flutter_pty)
(MIT, see `LICENSE`) with fixes needed by Next Terminal:

- **Windows:** command line, environment block and working directory are now
  converted from UTF-8 with `MultiByteToWideChar` instead of widening each byte,
  so non-ASCII paths (e.g. a Cyrillic user name) work.
- **Windows:** `argv[0]` is no longer duplicated on the command line, and
  arguments are quoted according to `CommandLineToArgvW` rules.
- **Linux/Android:** the child process is prepared like Termux does it:
  blocked signals inherited from the app are unblocked, signal dispositions
  reset, the app's file descriptors closed, and a failed `exec` exits instead
  of continuing as a copy of the app. Without this, proot hangs on Android.
- Dart bindings updated for current Dart FFI APIs.
