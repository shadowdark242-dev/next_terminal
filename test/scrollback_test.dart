import 'package:flutter_test/flutter_test.dart';
import 'package:xterm/xterm.dart';

String lineText(Terminal t, int index) =>
    t.buffer.lines[index].getText().trimRight();

void main() {
  Terminal make({int maxLines = 1000}) =>
      Terminal(maxLines: maxLines)..resize(40, 5);

  test('plain output scrolls into history', () {
    final t = make();
    for (var i = 1; i <= 12; i++) {
      t.write('line $i\r\n');
    }
    expect(t.buffer.height, greaterThan(5));
    expect(lineText(t, 0), 'line 1');
  });

  test('clear screen (CSI 2 J) keeps what was on screen in the history', () {
    final t = make();
    t.write('one\r\ntwo\r\nthree');
    t.write('\x1b[2J\x1b[H');
    expect(t.buffer.height, greaterThan(5));
    expect(lineText(t, 0), 'one');
    expect(lineText(t, 1), 'two');
    expect(lineText(t, 2), 'three');
    // The visible screen is empty.
    final top = t.buffer.height - 5;
    for (var i = 0; i < 5; i++) {
      expect(lineText(t, top + i), '');
    }
  });

  test('clear on an empty screen adds nothing', () {
    final t = make();
    t.write('\x1b[2J');
    expect(t.buffer.height, 5);
  });

  test('clear scrollback (CSI 3 J) still removes the history', () {
    final t = make();
    for (var i = 1; i <= 12; i++) {
      t.write('line $i\r\n');
    }
    t.write('\x1b[3J');
    expect(t.buffer.height, 5);
  });

  test('clear screen in the alternate screen leaves no history', () {
    final t = make();
    t.write('\x1b[?1049hfull screen\x1b[2J');
    t.write('\x1b[?1049l');
    expect(t.buffer.height, 5);
  });

  test(
    'scroll up (CSI S) over the whole screen keeps lines in the history',
    () {
      final t = make();
      t.write('a\r\nb\r\nc\r\nd\r\ne');
      t.write('\x1b[2S');
      expect(lineText(t, 0), 'a');
      expect(lineText(t, 1), 'b');
      expect(t.buffer.height, 7);
    },
  );

  test(
    'scroll up inside a region that does not start at the top is not saved',
    () {
      final t = make();
      t.write('a\r\nb\r\nc\r\nd\r\ne');
      t.write('\x1b[2;4r\x1b[S');
      expect(t.buffer.height, 5);
    },
  );

  test('the scrollback limit can be lowered and raised', () {
    final t = make(maxLines: 200);
    for (var i = 1; i <= 100; i++) {
      t.write('line $i\r\n');
    }
    expect(t.buffer.height, 101);
    t.setMaxLines(30);
    expect(t.buffer.height, 30);
    // The newest lines are kept.
    expect(lineText(t, 28), 'line 100');
    t.setMaxLines(500);
    for (var i = 101; i <= 150; i++) {
      t.write('line $i\r\n');
    }
    expect(t.buffer.height, 80);
    expect(lineText(t, 78), 'line 150');
  });

  test('sequence statistics are collected', () {
    final t = make();
    t.write('\x1b[2J\x1b[3J\x1b[1;4r\x1bM');
    expect(t.stats['ED2'], 1);
    expect(t.stats['ED3'], 1);
    expect(t.stats['DECSTBM'], 1);
    expect(t.stats['RI'], 1);
  });
}
