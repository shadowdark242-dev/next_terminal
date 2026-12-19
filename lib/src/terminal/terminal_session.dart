import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_pty/flutter_pty.dart';
import 'package:xterm/xterm.dart';

import '../services/app_log.dart';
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
    int scrollbackLines = 10000,
    this.conptyPassthrough = false,
  }) : _scrollbackLines = scrollbackLines,
       terminal = Terminal(
         maxLines: scrollbackLines + 40,
         platform: _targetPlatform,
       ) {
    _tracker = CommandLineTracker(terminal, onCommand: onCommand);
    terminal.onOutput = _onTerminalInput;
    terminal.versionName = 'NextTerminal $_version';
    terminal.foregroundRgb = _themeForeground;
    terminal.backgroundRgb = _themeBackground;
    terminal.cursorRgb = _themeForeground;
    terminal.onResize = (width, height, pixelWidth, pixelHeight) {
      _pty?.resize(height, width);
      // The buffer holds the history plus the screen.
      Future.microtask(() => terminal.setMaxLines(_scrollbackLines + height));
    };
    terminal.onTitleChange = (value) {
      _title = value.trim();
      notifyListeners();
    };
  }

  static const _version = '1.0';
  static const _themeForeground = 0xD7DAE0;
  static const _themeBackground = 0x1B1E24;

  int _scrollbackLines;

  /// Lines of history kept above the screen.
  int get scrollbackLines => _scrollbackLines;
  set scrollbackLines(int value) {
    _scrollbackLines = value;
    terminal.setMaxLines(value + terminal.viewHeight);
  }

  final int id;
  final ShellProfile shell;
  final String? workingDirectory;
  final Map<String, String> extraEnvironment;

  /// Windows: ask for ConPTY pass-through mode when the tab starts.
  final bool conptyPassthrough;

  /// How the pseudo console was created (see [Pty.conptyMode]).
  int conptyMode = 0;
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

  // Diagnostics for bug reports --------------------------------------------
  static const _outputTraceChars = 24000;
  static const _inputTraceChars = 3000;
  final StringBuffer _outputTrace = StringBuffer();
  final StringBuffer _inputTrace = StringBuffer();
  int outputChunks = 0;
  int inputEvents = 0;
  int parserErrors = 0;
  DateTime? lastOutputAt;
  DateTime? lastInputAt;

  void _trace(StringBuffer buffer, String text, int max) {
    buffer.write(text);
    if (buffer.length > max * 2) {
      final keep = buffer.toString().substring(buffer.length - max);
      buffer
        ..clear()
        ..write(keep);
    }
  }

  /// Feeds shell output to the emulator. A failure in the emulator must never
  /// stop later output or input, so it is logged and swallowed.
  void _emit(String text) {
    outputChunks++;
    lastOutputAt = DateTime.now();
    _trace(_outputTrace, text, _outputTraceChars);
    try {
      terminal.write(text);
    } catch (e, stack) {
      parserErrors++;
      AppLog.instance.add(
        'parser',
        'tab $id: $e\n${stack.toString().split('\n').take(6).join('\n')}\n'
            'while writing: ${escapeControl(text.length > 300 ? text.substring(0, 300) : text)}',
      );
    }
  }

  /// The last things sent to the shell, with control characters visible.
  String get recentInput {
    final text = _inputTrace.toString();
    return escapeControl(
      text.length > 240 ? text.substring(text.length - 240) : text,
    );
  }

  /// A multi-line description of the tab for the log and bug reports.
  String diagnostics({bool includeTrace = true}) {
    String ago(DateTime? t) => t == null
        ? 'never'
        : '${DateTime.now().difference(t).inMilliseconds} ms ago';
    final b = StringBuffer()
      ..writeln('Tab $id: ${shell.name} (${shell.id})')
      ..writeln(
        'Size: ${terminal.viewWidth}x${terminal.viewHeight}, '
        'buffer lines: ${terminal.buffer.lines.length}',
      )
      ..writeln(
        'Cursor: x=${terminal.buffer.cursorX} '
        'y=${terminal.buffer.cursorY}, visible=${terminal.cursorVisibleMode}',
      )
      ..writeln(
        'Process: ${_exited ? 'exited' : (_pty == null ? 'not started' : 'running')}'
        '${_preparing ? ' (preparing)' : ''}',
      )
      ..writeln(
        Platform.isWindows
            ? 'ConPTY: ${const ['classic', 'pass-through', 'pass-through refused, using classic'][conptyMode.clamp(0, 2)]}'
            : 'PTY: native',
      )
      ..writeln(
        'Modes: altBuffer=${terminal.isUsingAltBuffer} '
        'bracketedPaste=${terminal.bracketedPasteMode} '
        'mouse=${terminal.mouseMode.name}/${terminal.mouseReportMode.name} '
        'focusReport=${terminal.reportFocusMode} '
        'appCursorKeys=${terminal.cursorKeysMode} '
        'appKeypad=${terminal.appKeypadMode}',
      )
      ..writeln(
        'Seen: ${terminal.stats.isEmpty ? 'nothing special' : terminal.stats.entries.map((e) => '${e.key}=${e.value}').join(' ')}; '
        'history ${terminal.buffer.height - terminal.viewHeight} of '
        '$_scrollbackLines lines',
      )
      ..writeln(
        'Traffic: output chunks=$outputChunks (last ${ago(lastOutputAt)}), '
        'input events=$inputEvents (last ${ago(lastInputAt)}), '
        'parser errors=$parserErrors',
      );
    if (includeTrace) {
      b
        ..writeln()
        ..writeln('--- last input sent to the shell ---')
        ..writeln(escapeControl(_inputTrace.toString()))
        ..writeln()
        ..writeln('--- last output from the shell ---')
        ..writeln(escapeControl(_outputTrace.toString()));
    }
    return b.toString();
  }

  Future<void> start() async {
    _exited = false;
    _writeQueue.clear();
    _tracker.reset();

    final prepare = shell.prepare;
    if (prepare != null) {
      _preparing = true;
      notifyListeners();
      try {
        await prepare(_emit);
      } catch (e) {
        if (_disposed) return;
        _preparing = false;
        _exited = true;
        _emit(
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
      if (Platform.isWindows && conptyPassthrough) 'NT_CONPTY_PASSTHROUGH': '1',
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
    if (Platform.isWindows) {
      conptyMode = pty.conptyMode;
      AppLog.instance.add(
        'session',
        'tab $id: ConPTY ${const ['classic', 'pass-through', 'pass-through refused, using classic'][conptyMode.clamp(0, 2)]}',
      );
    }
    _watchdog?.cancel();
    final onTimeout = shell.onStartTimeout;
    if (onTimeout != null) {
      _watchdog = Timer(shell.startTimeout, () async {
        if (_disposed || !identical(pty, _pty)) return;
        final restart = await onTimeout(_emit);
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
          _emit(text);
        });

    AppLog.instance.add('session', 'tab $id: started ${shell.executable}');
    pty.exitCode.then((code) {
      AppLog.instance.add('session', 'tab $id: process exited with $code');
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
    inputEvents++;
    lastInputAt = DateTime.now();
    _trace(_inputTrace, data, _inputTraceChars);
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
    _send(const Utf8Encoder().convert(data));
  }

  // Input is handed to the pseudo terminal in small pieces. A large paste
  // written in one go can block the UI while the program is not reading, and
  // programs behind ConPTY lose characters when flooded.
  static const _writeChunk = 256;
  final List<Uint8List> _writeQueue = [];
  Timer? _writeTimer;

  void _send(Uint8List bytes) {
    final pty = _pty;
    if (pty == null) return;
    if (_writeQueue.isEmpty && bytes.length <= _writeChunk) {
      pty.write(bytes);
      return;
    }
    for (var i = 0; i < bytes.length; i += _writeChunk) {
      final end = i + _writeChunk < bytes.length
          ? i + _writeChunk
          : bytes.length;
      _writeQueue.add(Uint8List.sublistView(bytes, i, end));
    }
    _writeTimer ??= Timer.periodic(const Duration(milliseconds: 2), (timer) {
      if (_writeQueue.isEmpty || _pty == null || _disposed) {
        timer.cancel();
        _writeTimer = null;
        _writeQueue.clear();
        return;
      }
      _pty!.write(_writeQueue.removeAt(0));
    });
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

  /// Reports a left click at a screen cell (0-based column and row) to the
  /// program as an SGR mouse press and release.
  void sendClick(int column, int row) {
    if (_exited || _preparing) return;
    final x = column + 1;
    final y = row + 1;
    _send(const Utf8Encoder().convert('\x1b[<0;$x;${y}M\x1b[<0;$x;${y}m'));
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
      _send(const Utf8Encoder().convert('\x0c'));
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _watchdog?.cancel();
    _writeTimer?.cancel();
    _pty?.kill();
    _pty = null;
    controller.dispose();
    super.dispose();
  }
}
