import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/saved_command.dart';

/// Keeps the saved commands, the command history and user settings, and
/// persists them with `shared_preferences`.
class CommandStore extends ChangeNotifier {
  CommandStore._(this._prefs);

  static const _savedKey = 'saved_commands_v1';
  static const _insertMigrationKey = 'insert_on_tap_migrated';
  static const _historyKey = 'command_history_v1';
  static const _defaultShellKey = 'default_shell';
  static const _fontSizeKey = 'font_size';
  static const _sidebarWidthKey = 'sidebar_width';
  static const _sidebarVisibleKey = 'sidebar_visible';

  static const maxHistory = 300;

  final SharedPreferences _prefs;

  final List<SavedCommand> _saved = [];
  final List<String> _history = [];

  List<SavedCommand> get saved => List.unmodifiable(_saved);
  List<String> get history => List.unmodifiable(_history);

  static Future<CommandStore> load() async {
    final prefs = await SharedPreferences.getInstance();
    final store = CommandStore._(prefs);
    store._read();
    return store;
  }

  void _read() {
    final savedJson = _prefs.getString(_savedKey);
    if (savedJson == null) {
      _saved.addAll(_defaultCommands());
      _writeSaved();
    } else {
      try {
        final list = jsonDecode(savedJson) as List<dynamic>;
        _saved.addAll(
          list
              .whereType<Map<String, dynamic>>()
              .map(SavedCommand.fromJson)
              .where((c) => c.command.isNotEmpty),
        );
      } catch (e) {
        debugPrint('Could not read saved commands: $e');
      }
    }
    _history.addAll(_prefs.getStringList(_historyKey) ?? const []);

    // Version 1.0 ran commands on tap. Commands are now only typed into the
    // prompt by default.
    if (!(_prefs.getBool(_insertMigrationKey) ?? false)) {
      for (var i = 0; i < _saved.length; i++) {
        _saved[i] = _saved[i].copyWith(runImmediately: false);
      }
      _writeSaved();
      _prefs.setBool(_insertMigrationKey, true);
    }
  }

  List<SavedCommand> _defaultCommands() {
    var i = 0;
    SavedCommand c(String command, [String label = '']) =>
        SavedCommand(id: 'default-${i++}', command: command, label: label);
    if (Platform.isWindows) {
      return [
        c('git status'),
        c('dir'),
        c('ipconfig'),
        c('cls', 'Clear screen'),
      ];
    }
    if (Platform.isAndroid) {
      return [
        c('ls -la'),
        c('getprop ro.product.model', 'Device model'),
        c('df -h'),
        c('clear', 'Clear screen'),
      ];
    }
    return [
      c('git status'),
      c('ls -la'),
      c('df -h'),
      c('clear', 'Clear screen'),
    ];
  }

  // ---------------------------------------------------------------------------
  // Saved commands

  void addCommand(SavedCommand command) {
    _saved.add(command);
    _writeSaved();
    notifyListeners();
  }

  /// Puts a command back at [index], used to undo a delete.
  void insertCommand(int index, SavedCommand command) {
    _saved.insert(index.clamp(0, _saved.length), command);
    _writeSaved();
    notifyListeners();
  }

  void updateCommand(SavedCommand command) {
    final index = _saved.indexWhere((c) => c.id == command.id);
    if (index == -1) return;
    _saved[index] = command;
    _writeSaved();
    notifyListeners();
  }

  void removeCommand(String id) {
    _saved.removeWhere((c) => c.id == id);
    _writeSaved();
    notifyListeners();
  }

  void reorderCommand(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex -= 1;
    final item = _saved.removeAt(oldIndex);
    _saved.insert(newIndex, item);
    _writeSaved();
    notifyListeners();
  }

  bool isSaved(String command) => _saved.any((c) => c.command == command);

  void _writeSaved() {
    _prefs.setString(
      _savedKey,
      jsonEncode(_saved.map((c) => c.toJson()).toList()),
    );
  }

  // ---------------------------------------------------------------------------
  // History

  void addToHistory(String command) {
    final trimmed = command.trim();
    if (trimmed.isEmpty) return;
    _history.remove(trimmed);
    _history.insert(0, trimmed);
    if (_history.length > maxHistory) {
      _history.removeRange(maxHistory, _history.length);
    }
    _prefs.setStringList(_historyKey, _history);
    notifyListeners();
  }

  void removeFromHistory(String command) {
    _history.remove(command);
    _prefs.setStringList(_historyKey, _history);
    notifyListeners();
  }

  /// Puts a history entry back at [index], used to undo a delete.
  void insertHistory(int index, String command) {
    _history.remove(command);
    _history.insert(index.clamp(0, _history.length), command);
    _prefs.setStringList(_historyKey, _history);
    notifyListeners();
  }

  void clearHistory() {
    _history.clear();
    _prefs.setStringList(_historyKey, _history);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Settings

  String? get defaultShellId => _prefs.getString(_defaultShellKey);
  set defaultShellId(String? value) {
    if (value == null) {
      _prefs.remove(_defaultShellKey);
    } else {
      _prefs.setString(_defaultShellKey, value);
    }
    notifyListeners();
  }

  double get fontSize =>
      _prefs.getDouble(_fontSizeKey) ?? (Platform.isAndroid ? 12 : 14);
  set fontSize(double value) {
    _prefs.setDouble(_fontSizeKey, value.clamp(8, 32).toDouble());
    notifyListeners();
  }

  static const scrollbackKey = 'scrollback_lines';
  static const scrollbackDefault = 10000;
  static const scrollbackMin = 500;
  static const scrollbackMax = 100000;

  /// How many lines of history each terminal tab keeps.
  int get scrollbackLines => (_prefs.getInt(scrollbackKey) ?? scrollbackDefault)
      .clamp(scrollbackMin, scrollbackMax);
  set scrollbackLines(int value) {
    _prefs.setInt(
      scrollbackKey,
      value.clamp(scrollbackMin, scrollbackMax).toInt(),
    );
    notifyListeners();
  }

  /// Windows only: send plain clicks to programs that did not ask for mouse
  /// reports. Windows console programs (Codex, ...) ask for the mouse through
  /// the console API, not through escape sequences, and ConPTY turns the
  /// sequences back into console mouse events.
  bool get forwardClicks => _prefs.getBool('forward_clicks') ?? true;
  set forwardClicks(bool value) {
    _prefs.setBool('forward_clicks', value);
    notifyListeners();
  }

  /// Windows only: create the pseudo console in pass-through mode so programs'
  /// output reaches the terminal unchanged (needed for scrollback in Codex).
  bool get conptyPassthrough => _prefs.getBool('conpty_passthrough') ?? false;
  set conptyPassthrough(bool value) {
    _prefs.setBool('conpty_passthrough', value);
    notifyListeners();
  }

  double get sidebarWidth => _prefs.getDouble(_sidebarWidthKey) ?? 280;
  set sidebarWidth(double value) {
    _prefs.setDouble(_sidebarWidthKey, value);
    notifyListeners();
  }

  /// Whether the user was already asked for storage access on Android.
  bool get storagePrompted => _prefs.getBool('storage_prompted') ?? false;
  set storagePrompted(bool value) => _prefs.setBool('storage_prompted', value);

  bool get sidebarVisible => _prefs.getBool(_sidebarVisibleKey) ?? true;
  set sidebarVisible(bool value) {
    _prefs.setBool(_sidebarVisibleKey, value);
    notifyListeners();
  }
}
