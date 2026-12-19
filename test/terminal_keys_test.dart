import 'package:flutter_test/flutter_test.dart';
import 'package:xterm/xterm.dart';

void main() {
  late Terminal t;
  late List<String> out;

  setUp(() {
    t = Terminal()..resize(80, 24);
    out = [];
    t.onOutput = out.add;
  });

  String key(
    TerminalKey k, {
    bool shift = false,
    bool alt = false,
    bool ctrl = false,
  }) {
    out.clear();
    t.keyInput(k, shift: shift, alt: alt, ctrl: ctrl);
    return out.join();
  }

  test('Shift+Tab sends back-tab', () {
    expect(key(TerminalKey.tab, shift: true), '\x1b[Z');
  });

  test('modified arrows use the xterm modifier number', () {
    t.write('\x1b[?1049h'); // full screen: Shift+arrows go to the program
    expect(key(TerminalKey.arrowUp, shift: true), '\x1b[1;2A');
    expect(key(TerminalKey.arrowLeft, alt: true), '\x1b[1;3D');
    expect(key(TerminalKey.arrowRight, ctrl: true), '\x1b[1;5C');
    expect(key(TerminalKey.arrowDown, ctrl: true, shift: true), '\x1b[1;6B');
    expect(key(TerminalKey.delete, ctrl: true), '\x1b[3;5~');
  });

  test('plain arrows are untouched', () {
    expect(key(TerminalKey.arrowUp), '\x1b[A');
  });

  test('Alt+Enter keeps its ESC prefix', () {
    expect(key(TerminalKey.enter, alt: true), '\x1b\r');
  });

  test('Shift+Enter is a new line in full-screen programs', () {
    expect(key(TerminalKey.enter, shift: true), isNot('\x1b\r'));
    t.write('\x1b[?1004h');
    expect(key(TerminalKey.enter, shift: true), '\x1b\r');
  });

  test('Shift+Enter uses CSI u once the program asks for it', () {
    t.write('\x1b[>1u');
    expect(t.keyboardFlags, 1);
    expect(key(TerminalKey.enter, shift: true), '\x1b[13;2u');
    t.write('\x1b[<u');
    expect(t.keyboardFlags, 0);
  });

  test('modifyOtherKeys also enables CSI u for Shift+Enter', () {
    t.write('\x1b[>4;2m');
    expect(key(TerminalKey.enter, shift: true), '\x1b[13;2u');
  });

  test('keyboard protocol query reports the active flags', () {
    t.write('\x1b[>5u\x1b[?u');
    expect(out.last, '\x1b[?5u');
  });
}
