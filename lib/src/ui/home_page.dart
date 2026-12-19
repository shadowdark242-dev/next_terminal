import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:xterm/xterm.dart';

import '../services/android_storage.dart';
import '../services/command_store.dart';
import '../services/linux_env.dart';
import '../services/script_launcher.dart';
import '../models/saved_command.dart';
import '../services/shells.dart';
import '../terminal/terminal_session.dart';
import '../version.dart';
import 'app_theme.dart';
import 'command_editor.dart';
import 'extra_keys_bar.dart';
import 'log_dialogs.dart';
import 'settings_dialog.dart';
import 'sidebar.dart';

/// The main window: command sidebar on the left, terminal tabs on the right.
class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.store});

  final CommandStore store;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const _narrowBreakpoint = 720.0;
  static const _minSidebar = 200.0;
  static const _maxSidebar = 520.0;

  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _sessions = <TerminalSession>[];
  final _focusNodes = <int, FocusNode>{};
  List<ShellProfile> _shells = const [];
  int _active = 0;
  int _nextId = 1;
  String? _workingDirectory;
  Map<String, String> _extraEnv = const {};
  bool _ready = false;
  late double _sidebarWidth = widget.store.sidebarWidth;
  late final AppLifecycleListener _lifecycle;
  bool _storageRequested = false;
  bool _hasStorage = false;

  CommandStore get store => widget.store;
  TerminalSession? get _current => _sessions.isEmpty
      ? null
      : _sessions[_active.clamp(0, _sessions.length - 1)];

  static const _android = MethodChannel('next_terminal/android');

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _onResume);
    if (Platform.isAndroid) {
      _android.setMethodCallHandler((call) async {
        if (call.method == 'exitRequested') await _exitAll();
      });
    }
    _init();
  }

  /// Tells Android how many sessions run, so the foreground service and its
  /// notification ("N sessions", Exit, wake lock) match, like in Termux.
  void _reportSessions() {
    if (!Platform.isAndroid) return;
    final count = _sessions.length;
    _android
        .invokeMethod<void>('updateSessions', {'count': count})
        .then((_) {
          if (count > 0 && !_serviceChecked) {
            _serviceChecked = true;
            Future<void>.delayed(
              const Duration(seconds: 2),
              _checkNotificationService,
            );
          }
        })
        .catchError((Object e) {
          _showMessage('Background service failed: $e');
        });
  }

  bool _serviceChecked = false;

  /// Explains why the "N sessions" notification is missing, if it is.
  Future<void> _checkNotificationService() async {
    try {
      final status = await _android.invokeMapMethod<String, Object?>(
        'serviceStatus',
      );
      if (status == null || !mounted) return;
      if (status['notificationsEnabled'] == false) {
        _showMessage(
          'Notifications are turned off for Next Terminal, so sessions may '
          'stop in the background.',
          action: SnackBarAction(
            label: 'SETTINGS',
            onPressed: () => const AndroidStorage().openAppSettings(),
          ),
        );
      } else if (status['error'] != null) {
        _showMessage('Background service failed: ${status['error']}');
      }
    } catch (_) {}
  }

  void _showMessage(String text, {SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        action: action,
        duration: const Duration(seconds: 8),
      ),
    );
  }

  /// "Exit" in the notification: end every session and close the app.
  Future<void> _exitAll() async {
    for (final session in _sessions) {
      session.removeListener(_onSessionChanged);
      session.dispose();
    }
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    _focusNodes.clear();
    if (mounted) {
      setState(() {
        _sessions.clear();
        _active = 0;
      });
    } else {
      _sessions.clear();
    }
    _reportSessions();
    await _android.invokeMethod<void>('finish').catchError((_) {});
  }

  Future<void> _init() async {
    _shells = await const ShellDetector().detect();

    if (Platform.isAndroid) {
      // Apps can only write inside their own sandbox on Android, so use the
      // app's private files directory as the home directory.
      final home = await getApplicationSupportDirectory();
      final tmp = await getTemporaryDirectory();
      _workingDirectory = home.path;
      _extraEnv = {'HOME': home.path, 'TMPDIR': tmp.path};
    } else {
      final env = Platform.environment;
      _workingDirectory = Platform.isWindows ? env['USERPROFILE'] : env['HOME'];
    }

    if (!mounted) return;
    setState(() => _ready = true);
    _newTab();

    if (Platform.isAndroid) {
      _hasStorage = await const AndroidStorage().hasAccess();
      if (_hasStorage) {
        await const AndroidStorage().createLinks(_workingDirectory!);
      } else if (!store.storagePrompted) {
        store.storagePrompted = true;
        if (mounted) _askForStorage();
      }
      if (mounted) setState(() {});
    }
  }

  Future<void> _askForStorage() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Allow file access?'),
        content: const Text(
          'Next Terminal can work with the files on your phone '
          '(Downloads, Documents, DCIM, ...). They will be available in '
          'the terminal under ~/storage.\n\n'
          'On the next screen enable "Allow access to manage all files". '
          'You can change this later from the ⋮ menu.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (ok == true) await _requestStorage();
  }

  Future<void> _requestStorage() async {
    _storageRequested = true;
    await const AndroidStorage().requestAccess();
  }

  Future<void> _onResume() async {
    if (!Platform.isAndroid) return;
    // After "Exit" the engine stays alive; reopening starts a fresh tab.
    if (_ready && _sessions.isEmpty) _newTab();
    final had = _hasStorage;
    _hasStorage = await const AndroidStorage().hasAccess();
    if (_hasStorage && _workingDirectory != null) {
      await const AndroidStorage().createLinks(_workingDirectory!);
    }
    if (!mounted) return;
    setState(() {});
    if (_storageRequested && _hasStorage && !had) {
      _storageRequested = false;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('File access granted. Your files are in ~/storage'),
        ),
      );
      _current?.terminal.write(
        '\r\n\x1b[32mStorage linked: ~/storage/shared, ~/storage/downloads, '
        '~/storage/dcim ...\x1b[0m\r\n',
      );
    }
  }

  ShellProfile get _defaultShell {
    final id = store.defaultShellId;
    return _shells.firstWhere((s) => s.id == id, orElse: () => _shells.first);
  }

  void _newTab([ShellProfile? shell]) {
    final session = TerminalSession(
      id: _nextId++,
      shell: shell ?? _defaultShell,
      workingDirectory: _workingDirectory,
      extraEnvironment: _extraEnv,
      onCommand: store.addToHistory,
      scrollbackLines: store.scrollbackLines,
      conptyPassthrough: store.conptyPassthrough,
    );
    session.addListener(_onSessionChanged);
    _focusNodes[session.id] = FocusNode();
    setState(() {
      _sessions.add(session);
      _active = _sessions.length - 1;
    });
    _reportSessions();
    // Start after the first layout so the PTY gets the real window size.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      session.start();
      _focusActive();
    });
  }

  void _closeTab(int index) {
    final session = _sessions[index];
    session.removeListener(_onSessionChanged);
    session.dispose();
    _focusNodes.remove(session.id)?.dispose();
    setState(() {
      _sessions.removeAt(index);
      if (_active >= _sessions.length) _active = _sessions.length - 1;
      if (_active < 0) _active = 0;
    });
    _reportSessions();
    if (_sessions.isEmpty) {
      _newTab();
    } else {
      _focusActive();
    }
  }

  void _selectTab(int index) {
    if (index < 0 || index >= _sessions.length) return;
    setState(() => _active = index);
    _focusActive();
  }

  void _onSessionChanged() {
    if (mounted) setState(() {});
  }

  void _focusActive() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final session = _current;
      if (session == null) return;
      _focusNodes[session.id]?.requestFocus();
    });
  }

  /// Text typed into the current tab for a saved item. Script files become
  /// a command for the tab's shell, so they run in this tab.
  String _commandFor(SavedCommand command) {
    var path = command.scriptPath;
    if (!command.isScript || path == null) return command.command;
    if (path.startsWith('~/') || path.startsWith(r'~\')) {
      final env = Platform.environment;
      final home = env['HOME'] ?? env['USERPROFILE'] ?? '';
      path = '$home${path.substring(1)}';
    }
    return ScriptLauncher.current.command(
      path: path,
      shellId:
          _current?.shell.id ?? (_shells.isEmpty ? 'sh' : _defaultShell.id),
      inFolder: command.scriptInFolder,
      shebang: readShebang(path),
    );
  }

  void _run(String command) {
    _closeDrawerIfOpen();
    _current?.run(command);
    _focusActive();
  }

  void _insert(String command) {
    _closeDrawerIfOpen();
    _current?.insert(command);
    _focusActive();
  }

  void _closeDrawerIfOpen() {
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }
  }

  void _toggleSidebar(bool narrow) {
    if (narrow) {
      _scaffoldKey.currentState?.openDrawer();
    } else {
      store.sidebarVisible = !store.sidebarVisible;
      setState(() {});
    }
  }

  void _zoom(double delta) {
    store.fontSize = store.fontSize + delta;
    setState(() {});
  }

  Future<void> _copySelection() async {
    final text = _current?.selectedText;
    if (text == null) return;
    await Clipboard.setData(ClipboardData(text: text));
    _current?.controller.clearSelection();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text == null || text.isEmpty) return;
    _current?.terminal.paste(text);
    _focusActive();
  }

  Future<void> _saveSelectionAsCommand() async {
    final text = _current?.selectedText?.trim();
    final result = await showCommandEditor(context, initialCommand: text ?? '');
    if (result != null) store.addCommand(result);
  }

  /// Windows: a click in a program that did not enable mouse reports is still
  /// passed on, because console programs ask for the mouse in their own way
  /// and ConPTY drops the clicks unless they arrive as mouse sequences.
  void _forwardClick(TerminalSession session, CellOffset offset) {
    if (!Platform.isWindows || !store.forwardClicks) return;
    final terminal = session.terminal;
    if (terminal.mouseMode != MouseMode.none || terminal.isUsingAltBuffer) {
      return;
    }
    final row = offset.y - terminal.buffer.scrollBack;
    if (row < 0 || row >= terminal.viewHeight) return;
    if (session.selectedText != null) return;
    session.sendClick(offset.x, row);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final keys = HardwareKeyboard.instance;
    final ctrl = keys.isControlPressed || keys.isMetaPressed;
    final shift = keys.isShiftPressed;
    final key = event.logicalKey;

    if (ctrl && shift) {
      if (key == LogicalKeyboardKey.keyT) {
        _newTab();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyW) {
        _closeTab(_active);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyC) {
        _copySelection();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyV) {
        _paste();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyS) {
        _saveSelectionAsCommand();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyK) {
        _current?.clearScrollback();
        return KeyEventResult.handled;
      }
    }

    if (ctrl && !shift) {
      // Ctrl+C copies when something is selected, otherwise it is sent to
      // the shell as usual (interrupt).
      if (key == LogicalKeyboardKey.keyC && _current?.selectedText != null) {
        _copySelection();
        return KeyEventResult.handled;
      }
      // Ctrl+V pastes on Windows, like Windows Terminal does.
      if (key == LogicalKeyboardKey.keyV && Platform.isWindows) {
        _paste();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyB) {
        _toggleSidebar(MediaQuery.sizeOf(context).width < _narrowBreakpoint);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.equal ||
          key == LogicalKeyboardKey.add ||
          key == LogicalKeyboardKey.numpadAdd) {
        _zoom(1);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.minus ||
          key == LogicalKeyboardKey.numpadSubtract) {
        _zoom(-1);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.tab) {
        _selectTab((_active + (shift ? -1 : 1)) % _sessions.length);
        return KeyEventResult.handled;
      }
    }

    if (ctrl && shift && key == LogicalKeyboardKey.tab) {
      _selectTab((_active - 1 + _sessions.length) % _sessions.length);
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  Future<void> _showTerminalMenu(Offset position) async {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final hasSelection = _current?.selectedText != null;
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        position & const Size(1, 1),
        Offset.zero & overlay.size,
      ),
      items: [
        if (hasSelection)
          const PopupMenuItem(value: 'copy', child: Text('Copy')),
        const PopupMenuItem(value: 'paste', child: Text('Paste')),
        if (hasSelection)
          const PopupMenuItem(value: 'save', child: Text('Save as command')),
        const PopupMenuItem(value: 'clear', child: Text('Clear')),
      ],
    );
    switch (action) {
      case 'copy':
        _copySelection();
      case 'paste':
        _paste();
      case 'save':
        _saveSelectionAsCommand();
      case 'clear':
        _current?.clearScrollback();
    }
    _focusActive();
  }

  Future<void> _resetLinux() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset Linux environment?'),
        content: const Text(
          'All packages and files inside the Linux environment (including '
          '/root) will be deleted. It is downloaded again the next time you '
          'open a Linux tab. Files in shared storage are not touched.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    // Close Linux tabs first so proot does not keep files open.
    for (var i = _sessions.length - 1; i >= 0; i--) {
      if (_sessions[i].shell.id == 'alpine') _closeTab(i);
    }
    final linux = await LinuxEnvironment.create();
    var message = 'Linux environment removed';
    try {
      await linux?.uninstall();
    } catch (e) {
      message = '$e';
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _onOverflow(String action) async {
    switch (action) {
      case 'paste':
        await _paste();
      case 'copy':
        await _copySelection();
      case 'save':
        await _saveSelectionAsCommand();
      case 'clear':
        _current?.clearScrollback();
      case 'zoom-in':
        _zoom(1);
      case 'zoom-out':
        _zoom(-1);
      case 'storage':
        await _requestStorage();
      case 'app-settings':
        await const AndroidStorage().openAppSettings();
      case 'linux-reset':
        await _resetLinux();
      case 'settings':
        if (mounted) {
          final result = await showSettingsDialog(context, store);
          if (result != null) {
            store.scrollbackLines = result.scrollback;
            store.forwardClicks = result.forwardClicks;
            store.conptyPassthrough = result.conptyPassthrough;
            for (final session in _sessions) {
              session.scrollbackLines = store.scrollbackLines;
            }
          }
        }
      case 'log':
        if (mounted) await showLogDialog(context, _current);
      case 'about':
        if (mounted) {
          showAboutDialog(
            context: context,
            applicationName: 'Next Terminal',
            applicationVersion: appVersion,
          );
        }
      case 'linux-diagnose':
        // Shown in a dialog: writing into a terminal whose shell is running
        // would garble both the report and the shell's own output.
        final linux = await LinuxEnvironment.create();
        if (linux != null && mounted) {
          await showDialog<void>(
            context: context,
            builder: (context) => _DiagnosticsDialog(linux: linux),
          );
        }
    }
    _focusActive();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    for (final session in _sessions) {
      session.removeListener(_onSessionChanged);
      session.dispose();
    }
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < _narrowBreakpoint;
    final showExtraKeys = Platform.isAndroid || Platform.isIOS;

    final sidebar = CommandSidebar(
      store: store,
      onRun: _run,
      onInsert: _insert,
      resolve: _commandFor,
      onClose: narrow ? () => Navigator.of(context).pop() : null,
    );

    final terminalArea = Column(
      children: [
        _TabStrip(
          sessions: _sessions,
          active: _active,
          shells: _shells,
          defaultShellId: _shells.isEmpty ? null : _defaultShell.id,
          sidebarVisible: !narrow && store.sidebarVisible,
          onToggleSidebar: () => _toggleSidebar(narrow),
          onSelect: _selectTab,
          onClose: _closeTab,
          onNewTab: _newTab,
          onSetDefaultShell: (shell) {
            store.defaultShellId = shell.id;
            setState(() {});
          },
          hasSelection: _current?.selectedText != null,
          showStorage: Platform.isAndroid,
          hasLinux: _shells.any((s) => s.id == 'alpine'),
          hasStorage: _hasStorage,
          onOverflow: _onOverflow,
        ),
        Expanded(
          child: !_ready || _sessions.isEmpty
              ? const SizedBox.shrink()
              : IndexedStack(
                  index: _active.clamp(0, _sessions.length - 1),
                  children: [
                    for (final session in _sessions)
                      TerminalView(
                        session.terminal,
                        key: ValueKey(session.id),
                        controller: session.controller,
                        focusNode: _focusNodes[session.id],
                        autofocus: true,
                        theme: terminalTheme,
                        textStyle: TerminalStyle(
                          fontSize: store.fontSize,
                          fontFamily: 'monospace',
                          fontFamilyFallback: terminalFontFallback,
                        ),
                        padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
                        backgroundOpacity: 1,
                        onKeyEvent: _onKey,
                        onTapUp: (details, offset) =>
                            _forwardClick(session, offset),
                        // Letters and symbols work best with the plain
                        // text keyboard on phones.
                        keyboardType: TextInputType.visiblePassword,
                        // Soft keyboards do not report Backspace on an empty
                        // field; keep two placeholder characters so every
                        // Backspace arrives as a deletion.
                        deleteDetection: Platform.isAndroid || Platform.isIOS,
                        onSecondaryTapUp: (details, _) =>
                            _showTerminalMenu(details.globalPosition),
                        shortcuts: const {},
                      ),
                  ],
                ),
        ),
        if (showExtraKeys && _current != null)
          SafeArea(
            top: false,
            child: ExtraKeysBar(session: _current!, onPaste: _paste),
          ),
      ],
    );

    final scaffold = Scaffold(
      key: _scaffoldKey,
      drawer: narrow ? Drawer(width: 300, child: sidebar) : null,
      body: SafeArea(
        bottom: false,
        child: narrow || !store.sidebarVisible
            ? terminalArea
            : Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(width: _sidebarWidth, child: sidebar),
                  MouseRegion(
                    cursor: SystemMouseCursors.resizeColumn,
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onHorizontalDragUpdate: (d) => setState(() {
                        _sidebarWidth = (_sidebarWidth + d.delta.dx).clamp(
                          _minSidebar,
                          _maxSidebar,
                        );
                      }),
                      onHorizontalDragEnd: (_) =>
                          store.sidebarWidth = _sidebarWidth,
                      child: Container(width: 5, color: AppColors.border),
                    ),
                  ),
                  Expanded(child: terminalArea),
                ],
              ),
      ),
    );

    if (!Platform.isAndroid) return scaffold;
    // Like Termux: Back sends the app to the background, sessions keep running.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _android.invokeMethod<void>('moveToBack');
      },
      child: scaffold,
    );
  }
}

class _TabStrip extends StatelessWidget {
  const _TabStrip({
    required this.sessions,
    required this.active,
    required this.shells,
    required this.defaultShellId,
    required this.sidebarVisible,
    required this.onToggleSidebar,
    required this.onSelect,
    required this.onClose,
    required this.onNewTab,
    required this.onSetDefaultShell,
    required this.hasSelection,
    required this.showStorage,
    required this.hasLinux,
    required this.hasStorage,
    required this.onOverflow,
  });

  final bool hasSelection;
  final bool showStorage;
  final bool hasLinux;
  final bool hasStorage;
  final ValueChanged<String> onOverflow;

  final List<TerminalSession> sessions;
  final int active;
  final List<ShellProfile> shells;
  final String? defaultShellId;
  final bool sidebarVisible;
  final VoidCallback onToggleSidebar;
  final ValueChanged<int> onSelect;
  final ValueChanged<int> onClose;
  final void Function([ShellProfile? shell]) onNewTab;
  final ValueChanged<ShellProfile> onSetDefaultShell;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 42,
      decoration: const BoxDecoration(
        color: AppColors.sidebar,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Toggle commands panel (Ctrl+B)',
            onPressed: onToggleSidebar,
            icon: Icon(
              sidebarVisible ? Icons.menu_open : Icons.menu,
              size: 20,
              color: AppColors.textMuted,
            ),
          ),
          Expanded(
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: sessions.length,
              itemBuilder: (context, index) => _Tab(
                session: sessions[index],
                selected: index == active,
                canClose: true,
                onTap: () => onSelect(index),
                onClose: () => onClose(index),
              ),
            ),
          ),
          IconButton(
            tooltip: 'New tab (Ctrl+Shift+T)',
            onPressed: onNewTab,
            icon: const Icon(Icons.add, size: 20, color: AppColors.textMuted),
          ),
          PopupMenuButton<_ShellAction>(
            tooltip: 'Choose shell',
            icon: const Icon(
              Icons.keyboard_arrow_down,
              size: 20,
              color: AppColors.textMuted,
            ),
            onSelected: (action) {
              if (action.makeDefault) {
                onSetDefaultShell(action.shell);
              } else {
                onNewTab(action.shell);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                enabled: false,
                height: 30,
                child: Text(
                  'NEW TAB WITH',
                  style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                ),
              ),
              for (final shell in shells)
                PopupMenuItem(
                  value: _ShellAction(shell, makeDefault: false),
                  child: Row(
                    children: [
                      const Icon(Icons.terminal, size: 18),
                      const SizedBox(width: 12),
                      Expanded(child: Text(shell.name)),
                      if (shell.id == defaultShellId)
                        const Text(
                          'default',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted,
                          ),
                        ),
                    ],
                  ),
                ),
              if (shells.length > 1) ...[
                const PopupMenuDivider(),
                const PopupMenuItem(
                  enabled: false,
                  height: 30,
                  child: Text(
                    'DEFAULT SHELL',
                    style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                  ),
                ),
                for (final shell in shells)
                  PopupMenuItem(
                    value: _ShellAction(shell, makeDefault: true),
                    child: Row(
                      children: [
                        Icon(
                          shell.id == defaultShellId
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          size: 18,
                        ),
                        const SizedBox(width: 12),
                        Text(shell.name),
                      ],
                    ),
                  ),
              ],
            ],
          ),
          PopupMenuButton<String>(
            tooltip: 'More',
            icon: const Icon(
              Icons.more_vert,
              size: 20,
              color: AppColors.textMuted,
            ),
            onSelected: onOverflow,
            itemBuilder: (context) => [
              _item('paste', Icons.content_paste, 'Paste'),
              if (hasSelection) _item('copy', Icons.copy, 'Copy selection'),
              if (hasSelection)
                _item(
                  'save',
                  Icons.bookmark_add_outlined,
                  'Save selection as command',
                ),
              _item('clear', Icons.cleaning_services_outlined, 'Clear screen'),
              const PopupMenuDivider(),
              _item('zoom-in', Icons.text_increase, 'Bigger text'),
              _item('zoom-out', Icons.text_decrease, 'Smaller text'),
              if (showStorage) ...[
                const PopupMenuDivider(),
                _item(
                  'storage',
                  hasStorage ? Icons.folder : Icons.folder_off_outlined,
                  hasStorage ? 'File access: allowed' : 'Allow file access',
                ),
                _item(
                  'app-settings',
                  Icons.settings_outlined,
                  'App permissions',
                ),
              ],
              if (hasLinux) ...[
                const PopupMenuDivider(),
                _item(
                  'linux-diagnose',
                  Icons.medical_services_outlined,
                  'Linux diagnostics',
                ),
                _item(
                  'linux-reset',
                  Icons.restart_alt,
                  'Reset Linux environment',
                ),
              ],
              const PopupMenuDivider(),
              _item('log', Icons.receipt_long_outlined, 'Log'),
              _item('settings', Icons.settings_outlined, 'Settings'),
              const PopupMenuDivider(),
              _item('about', Icons.info_outline, 'About'),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }

  PopupMenuItem<String> _item(String value, IconData icon, String label) {
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.text),
          const SizedBox(width: 12),
          Text(label),
        ],
      ),
    );
  }
}

class _DiagnosticsDialog extends StatefulWidget {
  const _DiagnosticsDialog({required this.linux});

  final LinuxEnvironment linux;

  @override
  State<_DiagnosticsDialog> createState() => _DiagnosticsDialogState();
}

class _DiagnosticsDialogState extends State<_DiagnosticsDialog> {
  String _report = '';
  bool _done = false;

  @override
  void initState() {
    super.initState();
    widget.linux
        .diagnoseReport((text) {
          if (mounted) setState(() => _report = text);
        })
        .then((text) {
          if (mounted) {
            setState(() {
              _report = text;
              _done = true;
            });
          }
        });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          const Expanded(child: Text('Linux diagnostics')),
          if (!_done)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
        ],
      ),
      content: SizedBox(
        width: 640,
        height: 420,
        child: SingleChildScrollView(
          reverse: !_done,
          child: SelectableText(
            _report.isEmpty ? 'Running...' : _report,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontFamilyFallback: terminalFontFallback,
              fontSize: 12,
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _report.isEmpty
              ? null
              : () {
                  Clipboard.setData(ClipboardData(text: _report));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Report copied')),
                  );
                },
          child: const Text('Copy'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class _ShellAction {
  const _ShellAction(this.shell, {required this.makeDefault});

  final ShellProfile shell;
  final bool makeDefault;
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.session,
    required this.selected,
    required this.canClose,
    required this.onTap,
    required this.onClose,
  });

  final TerminalSession session;
  final bool selected;
  final bool canClose;
  final VoidCallback onTap;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTertiaryTapUp: (_) => onClose(),
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minWidth: 120, maxWidth: 220),
          padding: const EdgeInsets.only(left: 12, right: 4),
          decoration: BoxDecoration(
            color: selected ? AppColors.background : Colors.transparent,
            border: Border(
              top: BorderSide(
                color: selected ? AppColors.accent : Colors.transparent,
                width: 2,
              ),
              right: const BorderSide(color: AppColors.border),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                session.exited ? Icons.error_outline : Icons.terminal,
                size: 15,
                color: selected ? AppColors.text : AppColors.textMuted,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  session.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: selected ? AppColors.text : AppColors.textMuted,
                  ),
                ),
              ),
              if (canClose)
                IconButton(
                  tooltip: 'Close tab (Ctrl+Shift+W)',
                  visualDensity: VisualDensity.compact,
                  iconSize: 14,
                  onPressed: onClose,
                  icon: const Icon(Icons.close, color: AppColors.textMuted),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
