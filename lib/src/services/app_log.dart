import 'dart:collection';

import 'package:flutter/foundation.dart';
// The input diagnostics hook lives in the vendored xterm package.
// ignore: implementation_imports
import 'package:xterm/src/ui/custom_text_edit.dart';

/// One line of the in-app log.
class LogEntry {
  LogEntry(this.tag, this.message) : time = DateTime.now();

  final DateTime time;
  final String tag;
  final String message;

  @override
  String toString() {
    String two(int v) => v.toString().padLeft(2, '0');
    final t = '${two(time.hour)}:${two(time.minute)}:${two(time.second)}';
    return '$t [$tag] $message';
  }
}

/// A small in-memory log that survives only for the current run. It collects
/// app errors, terminal parser errors and input diagnostics so that a problem
/// can be reported with enough detail to fix it.
class AppLog extends ChangeNotifier {
  AppLog._();

  static final AppLog instance = AppLog._();

  static const _maxEntries = 1500;
  final Queue<LogEntry> _entries = Queue<LogEntry>();

  List<LogEntry> get entries => List.unmodifiable(_entries);

  String get text => _entries.map((e) => e.toString()).join('\n');

  void add(String tag, String message) {
    _entries.addLast(LogEntry(tag, message));
    while (_entries.length > _maxEntries) {
      _entries.removeFirst();
    }
    notifyListeners();
  }

  void clear() {
    _entries.clear();
    notifyListeners();
  }

  /// Hooks Flutter, platform and keyboard errors into the log.
  static void install() {
    final log = instance;
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      final stack = (details.stack?.toString() ?? '')
          .split('\n')
          .take(10)
          .join('\n');
      log.add('error', '${details.exceptionAsString()}\n$stack');
      if (previous != null) {
        previous(details);
      } else {
        FlutterError.presentError(details);
      }
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      final lines = stack.toString().split('\n').take(10).join('\n');
      log.add('error', '$error\n$lines');
      return true;
    };
    CustomTextEditState.debugLog = (message) => log.add('input', message);
    log.add('app', 'log started');
  }
}

/// Makes control characters visible, for reports and log lines.
String escapeControl(String text) {
  final out = StringBuffer();
  for (final unit in text.codeUnits) {
    switch (unit) {
      case 0x1b:
        out.write(r'\e');
      case 0x0d:
        out.write(r'\r');
      case 0x0a:
        out.write('\\n\n');
      case 0x09:
        out.write(r'\t');
      case 0x07:
        out.write(r'\a');
      case 0x7f:
        out.write(r'\x7f');
      default:
        if (unit < 0x20) {
          out.write('\\x${unit.toRadixString(16).padLeft(2, '0')}');
        } else {
          out.writeCharCode(unit);
        }
    }
  }
  return out.toString();
}
