import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_pty/flutter_pty.dart';
import 'package:xterm/xterm.dart';

import '../services/shells.dart';
import 'command_line_tracker.dart';

/// One terminal tab: a shell process running in a pseudo terminal plus the
/// terminal emulator state that renders its output.
class TerminalSession extends ChangeNotifier {
  TerminalSession({
    required this.id,
    required this.shell,
    required this.onCommand,
    this.workingDirectory,
    this.extraEnvironment = const {},
  }) : terminal = Terminal(maxLines: 10000, platform: _targetPlatform) {
    _tracker = CommandLineTracker(terminal, onCommand: onCommand);
    terminal.onOutput = _onTerminalInput;
    terminal.onResize = (width, height, pixelWidth, pixelHeight) {
      _pty?.resize(height, width);
    };
    terminal.onTitleChange = (value) {
      _title = value.trim();
      notifyListeners();
    };
  }

  final int id;
  final ShellProfile shell;
  final String? workingDirectory;
  final Map<String, String> extraEnvironment;
  final void Function(String command) onCommand;

  final Terminal terminal;
  final TerminalController controller = TerminalController();

  late final CommandLineTracker _tracker;
  Pty? _pty;
  bool _exited = false;
  String _title = '';
  bool _disposed = false;

  /// When set, the next typed letter is converted to a control character.
  /// Used by the on-screen "Ctrl" key on mobile.
  bool _ctrlLatched = false;
  bool get ctrlLatched => _ctrlLatched;
  set ctrlLatched(bool value) {
    if (_ctrlLatched == value) return;
    _ctrlLatched = value;
    notifyListeners();
  }

  bool get exited => _exited;

  String get title => _title.isEmpty ? shell.name : _title;

  static TerminalTargetPlatform get _targetPlatform {
    if (Platform.isWindows) return TerminalTargetPlatform.windows;
    if (Platform.isMacOS) return TerminalTargetPlatform.macos;
    if (Platform.isAndroid) return TerminalTargetPlatform.android;
    return TerminalTargetPlatform.linux;
  }

  bool _preparing = false;
  Timer? _watchdog;

  Future<void> start() async {
    _exited = false;
    _tracker.reset();

    final prepare = shell.prepare;
    if (prepare != null) {
      _preparing = true;
      notifyListeners();
      try {
        await prepare(terminal.write);
      } catch (e) {
        if (_disposed) return;
        _preparing = false;
        _exited = true;
        terminal.write(
          '\r\n\x1b[31mSetup failed: $e\x1b[0m\r\n'
          '\x1b[90mCheck your internet connection and press Enter to try again.'
          '\x1b[0m\r\n',
        );
        notifyListeners();
        return;
      }
      _preparing = false;
      if (_disposed) return;
    }

    final environment = <String, String>{
      // Pass the full environment through. Windows in particular needs
      // variables such as SystemRoot, PATHEXT and USERPROFILE.
      ...Platform.environment,
      'TERM': 'xterm-256color',
      'COLORTERM': 'truecolor',
      'TERM_PROGRAM': 'NextTerminal',
      ...extraEnvironment,
      ...shell.environment,
    }..removeWhere((key, _) => shell.unsetEnvironment.contains(key));

    try {
      _pty = Pty.start(
        shell.executable,
        arguments: shell.arguments,
        workingDirectory: shell.workingDirectory ?? workingDirectory,
        environment: environment,
        columns: terminal.viewWidth,
        rows: terminal.viewHeight,
      );
    } catch (e) {
      _pty = null;
      _exited = true;
      terminal.write(
        '\x1b[31mFailed to start ${shell.executable}: $e\x1b[0m\r\n',
      );
      notifyListeners();
      return;
    }

    final pty = _pty!;
    _watchdog?.cancel();
    final onTimeout = shell.onStartTimeout;
    if (onTimeout != null) {
      _watchdog = Timer(shell.startTimeout, () async {
        if (_disposed || !identical(pty, _pty)) return;
        final restart = await onTimeout(terminal.write);
        if (restart && !_disposed && identical(pty, _pty)) pty.kill();
      });
    }
    pty.output
        .cast<List<int>>()
        .transform(const Utf8Decoder(allowMalformed: true))
        .listen((text) {
          final marker = shell.readyMarker;
          if (_watchdog != null && (marker == null || text.contains(marker))) {
            _watchdog?.cancel();
            _watchdog = null;
          }
          terminal.write(text);
        });

    pty.exitCode.then((code) {
      if (_disposed || !identical(pty, _pty)) return;
      _exited = true;
      terminal.write(
        '\r\n\x1b[90m[Process exited with code $code. '
        'Press Enter to restart.]\x1b[0m\r\n',
      );
      notifyListeners();
    });

    notifyListeners();
  }

  void _onTerminalInput(String data) {
    if (_preparing) return;
    if (_exited) {
      if (data.contains('\r')) {
        terminal.write('\r\n');
        start();
      }
      return;
    }

    if (ctrlLatched && data.length == 1) {
      final code = data.toUpperCase().codeUnitAt(0);
      if (code >= 0x40 && code <= 0x5F) {
        data = String.fromCharCode(code - 0x40);
      }
      ctrlLatched = false;
    }

    _tracker.onInput(data);
    _pty?.write(const Utf8Encoder().convert(data));
  }

  /// Writes text produced by the app (not the shell) into the terminal.
  void writeLocal(String text) => terminal.write(text);

  /// Types [command] into the shell and presses Enter.
  void run(String command) {
    insert(command);
    terminal.textInput('\r');
  }

  /// Types [command] into the shell without pressing Enter.
  void insert(String command) {
    // Multi-line snippets are sent as a bracketed paste when the shell
    // supports it so that they are not executed line by line by accident.
    if (command.contains('\n')) {
      terminal.paste(command);
    } else {
      terminal.textInput(command);
    }
  }

  /// Sends raw input (for example a control character) to the shell.
  void sendRaw(String data) => terminal.textInput(data);

  /// Sends a special key, honouring the terminal's current key modes.
  void sendKey(TerminalKey key) => terminal.keyInput(key);

  String? get selectedText {
    final selection = controller.selection;
    if (selection == null) return null;
    final text = terminal.buffer.getText(selection);
    return text.isEmpty ? null : text;
  }

  void clearScrollback() {
    terminal.buffer.clear();
    terminal.buffer.setCursor(0, 0);
    // Ask Unix shells to redraw their prompt (Ctrl+L). cmd and PowerShell
    // have no equivalent that is safe to send while a line is being edited.
    if (!Platform.isWindows) {
      _pty?.write(const Utf8Encoder().convert('\x0c'));
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _watchdog?.cancel();
    _pty?.kill();
    _pty = null;
    controller.dispose();
    super.dispose();
  }
}
