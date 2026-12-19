import 'package:flutter_test/flutter_test.dart';
import 'package:xterm/xterm.dart';

void main() {
  test('a click is reported to programs that enabled mouse tracking', () {
    final t = Terminal()..resize(80, 24);
    final out = <String>[];
    t.onOutput = out.add;

    // Mouse off: nothing to report.
    expect(
      t.mouseInput(
        TerminalMouseButton.left,
        TerminalMouseButtonState.down,
        const CellOffset(3, 4),
      ),
      isFalse,
    );

    t.write('\x1b[?1000h\x1b[?1006h');
    expect(
      t.mouseInput(
        TerminalMouseButton.left,
        TerminalMouseButtonState.down,
        const CellOffset(3, 4),
      ),
      isTrue,
    );
    t.mouseInput(
      TerminalMouseButton.left,
      TerminalMouseButtonState.up,
      const CellOffset(3, 4),
    );
    expect(out, ['\x1b[<0;4;5M', '\x1b[<0;4;5m']);
  });
}
