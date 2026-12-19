import 'package:flutter_test/flutter_test.dart';
import 'package:next_terminal/src/terminal/command_line_tracker.dart';
import 'package:xterm/xterm.dart';

void main() {
  Future<List<String>> type(Terminal terminal, String data) async {
    final seen = <String>[];
    final tracker = CommandLineTracker(terminal, onCommand: seen.add);
    terminal.write('\$ ');
    tracker.onInput(data.substring(0, data.length - 1));
    terminal.write(data.substring(0, data.length - 1));
    tracker.onInput('\r');
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return seen;
  }

  test('records a command typed at a shell prompt', () async {
    final t = Terminal()..resize(80, 24);
    expect(await type(t, 'ls -la\r'), ['ls -la']);
  });

  test('ignores input to a TUI that asks for focus reports', () async {
    final t = Terminal()..resize(80, 24);
    t.write('\x1b[?1004h');
    expect(await type(t, 'hello claude\r'), isEmpty);
  });

  test('ignores input while the cursor is hidden', () async {
    final t = Terminal()..resize(80, 24);
    t.write('\x1b[?25l');
    expect(await type(t, 'x\r'), isEmpty);
  });
}
