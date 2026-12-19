import 'dart:io';

/// Builds the command line that runs a script file inside the *current*
/// shell of a tab, so it uses that tab instead of opening a new window.
/// Only scripts that explicitly open a new window themselves (for example
/// `start` in a .bat file) still do so.
class ScriptLauncher {
  const ScriptLauncher({required this.windows});

  /// Whether paths and shells are Windows ones.
  final bool windows;

  static ScriptLauncher get current =>
      ScriptLauncher(windows: Platform.isWindows);

  /// File types offered in the file picker.
  List<String> get extensions =>
      windows ? const ['bat', 'cmd', 'ps1', 'sh'] : const ['sh', 'bash', 'zsh'];

  /// [shellId] is the id of the tab's shell (see ShellDetector): `cmd`,
  /// `powershell`, `pwsh`, `gitbash`, `wsl`, `bash`, `zsh`, `sh`, ...
  /// With [inFolder] the script runs from its own folder and the tab's
  /// current folder is restored afterwards.
  /// [shebang] is the script's first line if it starts with `#!`.
  String command({
    required String path,
    required String shellId,
    bool inFolder = true,
    String? shebang,
  }) {
    final ext = path.contains('.')
        ? path.substring(path.lastIndexOf('.') + 1).toLowerCase()
        : '';
    switch (shellId) {
      case 'cmd':
        return _cmd(path, ext, inFolder);
      case 'powershell':
      case 'pwsh':
        return _powershell(path, ext, inFolder);
      case 'gitbash':
        return _posix(_gitBashPath(path), inFolder, shebang);
      case 'wsl':
        return _posix(_wslPath(path), inFolder, shebang);
      default:
        return windows
            ? _cmd(path, ext, inFolder)
            : _posix(path, inFolder, shebang);
    }
  }

  // --- cmd.exe ---------------------------------------------------------------

  String _cmd(String path, String ext, bool inFolder) {
    final String run;
    switch (ext) {
      case 'bat':
      case 'cmd':
        // `call` returns to this prompt instead of ending the session.
        run = 'call "$path"';
      case 'ps1':
        run = 'powershell -NoProfile -ExecutionPolicy Bypass -File "$path"';
      case 'sh':
        run = 'bash "$path"';
      default:
        run = '"$path"';
    }
    if (!inFolder) return run;
    return 'pushd "${_dirname(path)}" && ($run & popd)';
  }

  // --- PowerShell ------------------------------------------------------------

  String _powershell(String path, String ext, bool inFolder) {
    final quoted = _psQuote(path);
    final String run;
    switch (ext) {
      case 'ps1':
        // Allow running local scripts in this session only.
        run =
            'Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force; '
            '& $quoted';
      case 'sh':
        run = 'bash $quoted';
      default:
        run = '& $quoted';
    }
    if (!inFolder) return run;
    return 'Push-Location -LiteralPath ${_psQuote(_dirname(path))}; '
        'try { $run } finally { Pop-Location }';
  }

  static String _psQuote(String s) => "'${s.replaceAll("'", "''")}'";

  // --- POSIX shells ----------------------------------------------------------

  String _posix(String path, bool inFolder, String? shebang) {
    final quoted = _shQuote(path);
    String interpreter = 'sh';
    if (shebang != null && shebang.startsWith('#!')) {
      final line = shebang.substring(2).trim();
      if (line.isNotEmpty) interpreter = line;
    }
    final run = '$interpreter $quoted';
    if (!inFolder) return run;
    // A subshell: the tab's own folder does not change.
    final dir = path.contains('/')
        ? path.substring(0, path.lastIndexOf('/'))
        : '.';
    return '(cd ${_shQuote(dir.isEmpty ? '/' : dir)} && $run)';
  }

  static String _shQuote(String s) => "'${s.replaceAll("'", "'\\''")}'";

  // --- paths -----------------------------------------------------------------

  String _dirname(String path) {
    final i = path.lastIndexOf(windows ? RegExp(r'[\\/]') : RegExp('/'));
    if (i <= 0) return windows ? '.' : '/';
    // Keep "C:\" for files in a drive's root.
    if (windows && i == 2 && path[1] == ':') return path.substring(0, 3);
    return path.substring(0, i);
  }

  static String _gitBashPath(String path) => _driveToPosix(path, '/');

  static String _wslPath(String path) => _driveToPosix(path, '/mnt/');

  static String _driveToPosix(String path, String prefix) {
    final m = RegExp(r'^([A-Za-z]):[\\/](.*)$').firstMatch(path);
    if (m == null) return path.replaceAll('\\', '/');
    return '$prefix${m.group(1)!.toLowerCase()}/${m.group(2)!.replaceAll('\\', '/')}';
  }
}

/// Reads the first line of [path] if it is a `#!` line.
String? readShebang(String path) {
  try {
    final raf = File(path).openSync();
    try {
      final bytes = raf.readSync(256);
      final text = String.fromCharCodes(bytes);
      final line = text.split('\n').first.trimRight();
      return line.startsWith('#!') ? line : null;
    } finally {
      raf.closeSync();
    }
  } catch (_) {
    return null;
  }
}
