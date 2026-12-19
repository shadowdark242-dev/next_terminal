import 'dart:async';

import 'package:xterm/xterm.dart';

/// Detects commands the user submits in a terminal so they can be added to
/// the "Recent" list.
///
/// Instead of trying to re-implement the shell's line editor (tab completion,
/// history recall with the arrow keys, ...), the tracker remembers where the
/// cursor was when the user started typing and, shortly after Enter, reads
/// the text the shell actually echoed from that position.
class CommandLineTracker {
  CommandLineTracker(this.terminal, {required this.onCommand});

  final Terminal terminal;
  final void Function(String command) onCommand;

  BufferLine? _startLine;
  int _startRow = 0;
  int _startCol = 0;

  void reset() => _startLine = null;

  /// True while a program other than the shell's own line editor owns the
  /// screen: vim and htop (alternate buffer), and TUIs such as Claude Code
  /// that ask for focus or mouse reports or hide the cursor. What is typed
  /// there is not a shell command.
  bool get _inFullScreenProgram =>
      terminal.isUsingAltBuffer ||
      terminal.reportFocusMode ||
      terminal.mouseMode != MouseMode.none ||
      !terminal.cursorVisibleMode;

  void onInput(String data) {
    if (_inFullScreenProgram) {
      reset();
      return;
    }

    // Ctrl+C / Ctrl+D abandon the current line.
    if (data == '\x03' || data == '\x04') {
      reset();
      return;
    }

    _markStart();

    if (data.contains('\r') || data.contains('\n')) {
      final line = _startLine;
      final row = _startRow;
      final col = _startCol;
      reset();
      if (line == null) return;
      // Give the shell a moment to echo what was typed or pasted.
      Timer(const Duration(milliseconds: 120), () => _capture(line, row, col));
    }
  }

  void _markStart() {
    if (_startLine != null) return;
    final buffer = terminal.buffer;
    final row = buffer.absoluteCursorY;
    if (row < 0 || row >= buffer.lines.length) return;
    _startRow = row;
    _startCol = buffer.cursorX;
    _startLine = buffer.lines[row];
  }

  void _capture(BufferLine line, int row, int col) {
    if (terminal.isUsingAltBuffer) return;
    final lines = terminal.buffer.lines;

    // The buffer may have trimmed old lines in the meantime, so locate the
    // line object again instead of trusting the absolute index.
    var index = row < lines.length && identical(lines[row], line) ? row : -1;
    if (index == -1) {
      for (
        var i = (row < lines.length ? row : lines.length - 1);
        i >= 0 && i > row - 5000;
        i--
      ) {
        if (identical(lines[i], line)) {
          index = i;
          break;
        }
      }
    }
    if (index == -1) return;

    final text = StringBuffer(lines[index].getText(col));
    for (var i = index + 1; i < lines.length && lines[i].isWrapped; i++) {
      text.write(lines[i].getText());
    }

    final command = text.toString().trim();
    if (command.isNotEmpty) onCommand(command);
  }
}
