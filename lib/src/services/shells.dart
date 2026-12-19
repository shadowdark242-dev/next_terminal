import 'dart:io';

import 'linux_env.dart';

/// Describes a shell that can be started inside a terminal tab.
class ShellProfile {
  const ShellProfile({
    required this.id,
    required this.name,
    required this.executable,
    this.arguments = const [],
    this.workingDirectory,
    this.environment = const {},
    this.unsetEnvironment = const {},
    this.prepare,
    this.onStartTimeout,
    this.startTimeout = const Duration(seconds: 15),
    this.readyMarker,
  });

  /// Stable identifier used to remember the user's default shell.
  final String id;

  /// Name shown in the UI, e.g. "PowerShell".
  final String name;

  final String executable;
  final List<String> arguments;

  /// Overrides the tab's default start folder.
  final String? workingDirectory;

  /// Extra environment variables for this shell.
  final Map<String, String> environment;

  /// Inherited environment variables to remove (for example LD_PRELOAD).
  final Set<String> unsetEnvironment;

  /// Optional async step that runs before the shell starts (for example the
  /// first-time setup of the Linux environment). Progress is written to the
  /// terminal with the given callback.
  final Future<void> Function(void Function(String text) write)? prepare;

  /// Called when the shell has printed nothing [startTimeout] after starting.
  /// Returns `true` if the shell should be restarted (for example because a
  /// different configuration was selected).
  final Future<bool> Function(void Function(String text) write)? onStartTimeout;
  final Duration startTimeout;

  /// Output that proves the shell is up. Until it appears, [onStartTimeout]
  /// may fire. When `null`, any output counts.
  final String? readyMarker;

  @override
  String toString() => 'ShellProfile($id, $executable ${arguments.join(' ')})';
}

/// Finds the shells that are installed on this machine.
class ShellDetector {
  const ShellDetector();

  Future<List<ShellProfile>> detect() async {
    if (Platform.isWindows) return _windows();
    if (Platform.isAndroid) return _android();
    return _unix();
  }

  List<ShellProfile> _windows() {
    final env = Platform.environment;
    final systemRoot = env['SystemRoot'] ?? env['SYSTEMROOT'] ?? r'C:\Windows';
    final programFiles = env['ProgramFiles'] ?? r'C:\Program Files';
    final result = <ShellProfile>[];

    final pwsh =
        _findOnPath('pwsh.exe') ??
        _firstExisting(['$programFiles\\PowerShell\\7\\pwsh.exe']);
    if (pwsh != null) {
      result.add(
        ShellProfile(
          id: 'pwsh',
          name: 'PowerShell 7',
          executable: pwsh,
          arguments: const ['-NoLogo'],
        ),
      );
    }

    final powershell = _firstExisting([
      '$systemRoot\\System32\\WindowsPowerShell\\v1.0\\powershell.exe',
    ]);
    if (powershell != null) {
      result.add(
        ShellProfile(
          id: 'powershell',
          name: 'Windows PowerShell',
          executable: powershell,
          arguments: const ['-NoLogo'],
        ),
      );
    }

    final cmd =
        env['ComSpec'] ?? env['COMSPEC'] ?? '$systemRoot\\System32\\cmd.exe';
    result.add(
      ShellProfile(id: 'cmd', name: 'Command Prompt', executable: cmd),
    );

    final gitBash = _firstExisting([
      '$programFiles\\Git\\bin\\bash.exe',
      if (env['LOCALAPPDATA'] != null)
        '${env['LOCALAPPDATA']}\\Programs\\Git\\bin\\bash.exe',
    ]);
    if (gitBash != null) {
      result.add(
        ShellProfile(
          id: 'gitbash',
          name: 'Git Bash',
          executable: gitBash,
          arguments: const ['--login', '-i'],
        ),
      );
    }

    final wsl = _firstExisting(['$systemRoot\\System32\\wsl.exe']);
    if (wsl != null) {
      result.add(ShellProfile(id: 'wsl', name: 'WSL', executable: wsl));
    }

    return result;
  }

  Future<List<ShellProfile>> _android() async {
    final sh = _firstExisting(['/system/bin/sh']) ?? 'sh';
    final linux = await LinuxEnvironment.create();
    return [
      if (linux != null) linux.profile,
      ShellProfile(id: 'sh', name: 'Android shell', executable: sh),
    ];
  }

  List<ShellProfile> _unix() {
    final candidates = <String>[];
    final userShell = Platform.environment['SHELL'];
    if (userShell != null && userShell.isNotEmpty) candidates.add(userShell);

    try {
      final lines = File('/etc/shells').readAsLinesSync();
      for (final line in lines) {
        final trimmed = line.trim();
        if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
        candidates.add(trimmed);
      }
    } catch (_) {
      candidates.addAll(['/bin/bash', '/bin/zsh', '/usr/bin/fish', '/bin/sh']);
    }

    final seenNames = <String>{};
    final result = <ShellProfile>[];
    for (final path in candidates) {
      final name = path.split('/').last;
      // Skip non-interactive helpers and duplicates such as /usr/bin/bash.
      if (const {
        'nologin',
        'false',
        'git-shell',
        'rbash',
        'tmux',
        'screen',
      }.contains(name)) {
        continue;
      }
      if (!seenNames.add(name)) continue;
      if (!File(path).existsSync()) {
        seenNames.remove(name);
        continue;
      }
      result.add(
        ShellProfile(id: name, name: _prettyName(name), executable: path),
      );
    }

    if (result.isEmpty) {
      result.add(
        const ShellProfile(id: 'sh', name: 'sh', executable: '/bin/sh'),
      );
    }
    return result;
  }

  String _prettyName(String name) {
    switch (name) {
      case 'bash':
        return 'Bash';
      case 'zsh':
        return 'Zsh';
      case 'fish':
        return 'Fish';
      case 'dash':
        return 'Dash';
      case 'sh':
        return 'sh';
      default:
        return name;
    }
  }

  String? _findOnPath(String fileName) {
    final path =
        Platform.environment['PATH'] ?? Platform.environment['Path'] ?? '';
    final separator = Platform.isWindows ? ';' : ':';
    for (final dir in path.split(separator)) {
      if (dir.isEmpty) continue;
      final candidate = '$dir${Platform.pathSeparator}$fileName';
      if (File(candidate).existsSync()) return candidate;
    }
    return null;
  }

  String? _firstExisting(List<String> paths) {
    for (final path in paths) {
      if (File(path).existsSync()) return path;
    }
    return null;
  }
}
