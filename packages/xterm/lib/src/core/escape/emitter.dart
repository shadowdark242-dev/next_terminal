class EscapeEmitter {
  const EscapeEmitter();

  String primaryDeviceAttributes() {
    return '\x1b[?1;2c';
  }

  String secondaryDeviceAttributes() {
    const model = 0;
    const version = 0;
    return '\x1b[>$model;$version;0c';
  }

  String tertiaryDeviceAttributes() {
    return '\x1bP!|00000000\x1b\\';
  }

  String operatingStatus() {
    return '\x1b[0n';
  }

  /// [x] and [y] are 1-based.
  String cursorPosition(int x, int y) {
    return '\x1b[$y;${x}R';
  }

  String decCursorPosition(int x, int y) {
    return '\x1b[?$y;${x}R';
  }

  String xtVersion(String name) {
    return '\x1bP>|$name\x1b\\';
  }

  /// Reply to `CSI ? u` (kitty keyboard protocol query): no flags are active.
  String keyboardProtocolFlags(int flags) {
    return '\x1b[?${flags}u';
  }

  /// Reply to DECRQM. [state]: 0 unknown, 1 set, 2 reset.
  String modeReport(int mode, int state, {required bool dec}) {
    return '\x1b[${dec ? '?' : ''}$mode;$state\$y';
  }

  /// Reply to an OSC 10/11/12 colour query.
  String colorReport(String code, int rgb) {
    String part(int v) {
      final h = v.toRadixString(16).padLeft(2, '0');
      return '$h$h';
    }

    final r = part((rgb >> 16) & 0xff);
    final g = part((rgb >> 8) & 0xff);
    final b = part(rgb & 0xff);
    return '\x1b]$code;rgb:$r/$g/$b\x1b\\';
  }

  /// Reply to `CSI ? 996 n`: 1 = dark, 2 = light.
  String colorScheme(bool dark) {
    return '\x1b[?997;${dark ? 1 : 2}n';
  }

  String bracketedPaste(String text) {
    return '\x1b[200~$text\x1b[201~';
  }

  String size(int rows, int cols) {
    return '\x1b[8;$rows;${cols}t';
  }
}
