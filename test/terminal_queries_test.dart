import 'package:flutter_test/flutter_test.dart';
import 'package:xterm/xterm.dart';

/// Replies a terminal gives to the queries modern TUIs such as Claude Code
/// send on start-up. Programs wait for them, so silence makes them slow or
/// broken.
void main() {
  late Terminal terminal;
  late List<String> out;

  setUp(() {
    terminal = Terminal();
    terminal.resize(80, 24);
    terminal.backgroundRgb = 0x1b1e24;
    terminal.foregroundRgb = 0xd7dae0;
    out = [];
    terminal.onOutput = out.add;
  });

  test('background colour query (OSC 11)', () {
    terminal.write('\x1b]11;?\x07');
    expect(out, ['\x1b]11;rgb:1b1b/1e1e/2424\x1b\\']);
  });

  test('foreground colour query (OSC 10)', () {
    terminal.write('\x1b]10;?\x1b\\');
    expect(out, ['\x1b]10;rgb:d7d7/dada/e0e0\x1b\\']);
  });

  test('XTVERSION', () {
    terminal.versionName = 'NextTerminal 1.0';
    terminal.write('\x1b[>0q');
    expect(out, ['\x1bP>|NextTerminal 1.0\x1b\\']);
  });

  test('kitty keyboard protocol query says no flags are active', () {
    terminal.write('\x1b[?u');
    expect(out, ['\x1b[?0u']);
  });

  test('keyboard protocol push/pop is silent', () {
    terminal.write('\x1b[>1u\x1b[<u\x1b[=5u');
    expect(out, isEmpty);
  });

  test('cursor position report is 1-based', () {
    terminal.write('\x1b[5;10H\x1b[6n');
    expect(out, ['\x1b[5;10R']);
  });

  test('DEC cursor position report', () {
    terminal.write('\x1b[2;3H\x1b[?6n');
    expect(out, ['\x1b[?2;3R']);
  });

  test('mode report (DECRQM)', () {
    terminal.write('\x1b[?2004\$p');
    terminal.write('\x1b[?2004h\x1b[?2004\$p');
    terminal.write('\x1b[?2026\$p');
    expect(out, ['\x1b[?2004;2\$y', '\x1b[?2004;1\$y', '\x1b[?2026;0\$y']);
  });

  test('dark colour scheme report', () {
    terminal.write('\x1b[?996n');
    expect(out, ['\x1b[?997;1n']);
  });

  test('modifyOtherKeys is not treated as text style', () {
    terminal.write('\x1b[>4;2m\x1b[?4mX');
    final cell = terminal.buffer.lines[0];
    expect(cell.getCodePoint(0), 'X'.codeUnitAt(0));
    final style = terminal.cursor;
    expect(style.isUnderline, isFalse);
    expect(style.isFaint, isFalse);
  });

  test('text area size report', () {
    terminal.write('\x1b[18t');
    expect(out, ['\x1b[8;24;80t']);
  });

  String row0() {
    final line = terminal.buffer.lines[0];
    final b = StringBuffer();
    for (var x = 0; x < 20; x++) {
      final c = line.getCodePoint(x);
      b.write(c == 0 ? ' ' : String.fromCharCode(c));
    }
    return b.toString().trim();
  }

  test('APC / DCS / PM strings are swallowed, not printed', () {
    // The kitty graphics support query Claude Code sends on start-up.
    terminal.write('A\x1b_Gi=31337,s=1,v=1,a=q,t=d,f=24;AAAA\x1b\\B');
    terminal.write('\x1bP+q544e\x1b\\C\x1b^private\x07D');
    expect(row0(), 'ABCD');
  });

  test('a string sequence split across chunks is still swallowed', () {
    terminal.write('X\x1b_Gi=1;AA');
    terminal.write('AA\x1b');
    terminal.write('\\Y');
    expect(row0(), 'XY');
  });
}
