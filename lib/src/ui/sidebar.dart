import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/saved_command.dart';
import '../services/command_store.dart';
import 'app_theme.dart';
import 'command_editor.dart';
import 'command_icons.dart';

/// The left panel with saved commands and recent history.
class CommandSidebar extends StatefulWidget {
  const CommandSidebar({
    super.key,
    required this.store,
    required this.onRun,
    required this.onInsert,
    required this.resolve,
    this.onClose,
  });

  final CommandStore store;

  /// Types the command and presses Enter in the active tab.
  final ValueChanged<String> onRun;

  /// Types the command without pressing Enter.
  final ValueChanged<String> onInsert;

  /// Turns a saved item into the text typed into the current tab; scripts
  /// become a command for the tab's shell.
  final String Function(SavedCommand command) resolve;

  /// Shown as a close button when the sidebar lives in a drawer.
  final VoidCallback? onClose;

  @override
  State<CommandSidebar> createState() => _CommandSidebarState();
}

class _CommandSidebarState extends State<CommandSidebar> {
  final _search = TextEditingController();
  String _query = '';

  CommandStore get store => widget.store;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(String text) =>
      _query.isEmpty || text.toLowerCase().contains(_query.toLowerCase());

  Future<void> _addCommand([String initial = '']) async {
    final result = await showCommandEditor(context, initialCommand: initial);
    if (result != null) store.addCommand(result);
  }

  Future<void> _editCommand(SavedCommand command) async {
    final result = await showCommandEditor(context, existing: command);
    if (result != null) store.updateCommand(result);
  }

  void _activateSaved(SavedCommand command) {
    if (command.runImmediately) {
      widget.onRun(widget.resolve(command));
    } else {
      widget.onInsert(widget.resolve(command));
    }
  }

  Future<void> _showSavedMenu(SavedCommand command, Offset position) async {
    final index = store.saved.indexOf(command);
    final action = await _showMenuAt<String>(position, [
      _menuItem('run', Icons.play_arrow_rounded, 'Run'),
      _menuItem('insert', Icons.keyboard_outlined, 'Insert without running'),
      _menuItem('copy', Icons.copy_rounded, 'Copy'),
      const PopupMenuDivider(),
      _menuItem('edit', Icons.edit_outlined, 'Edit'),
      if (index > 0) _menuItem('up', Icons.arrow_upward_rounded, 'Move up'),
      if (index < store.saved.length - 1)
        _menuItem('down', Icons.arrow_downward_rounded, 'Move down'),
      _menuItem('delete', Icons.delete_outline, 'Delete', danger: true),
    ]);
    switch (action) {
      case 'run':
        widget.onRun(widget.resolve(command));
      case 'insert':
        widget.onInsert(widget.resolve(command));
      case 'copy':
        Clipboard.setData(ClipboardData(text: command.command));
      case 'edit':
        _editCommand(command);
      case 'up':
        store.reorderCommand(index, index - 1);
      case 'down':
        store.reorderCommand(index, index + 2);
      case 'delete':
        _deleteSaved(command);
    }
  }

  Future<void> _showHistoryMenu(String command, Offset position) async {
    final action = await _showMenuAt<String>(position, [
      _menuItem('run', Icons.play_arrow_rounded, 'Run'),
      _menuItem('insert', Icons.keyboard_outlined, 'Insert without running'),
      _menuItem('copy', Icons.copy_rounded, 'Copy'),
      const PopupMenuDivider(),
      _menuItem('save', Icons.bookmark_add_outlined, 'Save command'),
      _menuItem(
        'remove',
        Icons.close_rounded,
        'Remove from history',
        danger: true,
      ),
    ]);
    switch (action) {
      case 'run':
        widget.onRun(command);
      case 'insert':
        widget.onInsert(command);
      case 'copy':
        Clipboard.setData(ClipboardData(text: command));
      case 'save':
        _addCommand(command);
      case 'remove':
        _deleteHistory(command);
    }
  }

  void _deleteSaved(SavedCommand command) {
    final index = store.saved.indexOf(command);
    store.removeCommand(command.id);
    _showUndo('Deleted "${command.displayName}"', () {
      store.insertCommand(index, command);
    });
  }

  void _deleteHistory(String command) {
    final index = store.history.indexOf(command);
    store.removeFromHistory(command);
    _showUndo('Removed from history', () {
      store.insertHistory(index, command);
    });
  }

  void _showUndo(String message, VoidCallback undo) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message, maxLines: 1, overflow: TextOverflow.ellipsis),
          duration: const Duration(seconds: 4),
          action: SnackBarAction(label: 'UNDO', onPressed: undo),
        ),
      );
  }

  /// Swipe left to delete, like in most mobile apps.
  Widget _swipeToDelete({
    required Key key,
    required VoidCallback onDelete,
    required Widget child,
  }) {
    return Dismissible(
      key: key,
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDelete(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: AppColors.danger.withValues(alpha: 0.85),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      child: child,
    );
  }

  Future<T?> _showMenuAt<T>(Offset position, List<PopupMenuEntry<T>> items) {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    return showMenu<T>(
      context: context,
      position: RelativeRect.fromRect(
        position & const Size(1, 1),
        Offset.zero & overlay.size,
      ),
      items: items,
    );
  }

  PopupMenuItem<String> _menuItem(
    String value,
    IconData icon,
    String label, {
    bool danger = false,
  }) {
    final color = danger ? AppColors.danger : AppColors.text;
    return PopupMenuItem<String>(
      value: value,
      height: 38,
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 12),
          Text(label, style: TextStyle(color: color, fontSize: 14)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final saved = store.saved.where(
          (c) => _matches(c.command) || _matches(c.label),
        );
        final history = store.history.where(_matches);

        return Container(
          color: AppColors.sidebar,
          child: SafeArea(
            right: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 8, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _search,
                          onChanged: (value) => setState(() => _query = value),
                          style: const TextStyle(fontSize: 14),
                          decoration: InputDecoration(
                            hintText: 'Search commands',
                            prefixIcon: const Icon(Icons.search, size: 18),
                            prefixIconConstraints: const BoxConstraints(
                              minWidth: 36,
                              minHeight: 36,
                            ),
                            suffixIcon: _query.isEmpty
                                ? null
                                : IconButton(
                                    icon: const Icon(Icons.close, size: 16),
                                    onPressed: () {
                                      _search.clear();
                                      setState(() => _query = '');
                                    },
                                  ),
                          ),
                        ),
                      ),
                      if (widget.onClose != null)
                        IconButton(
                          tooltip: 'Close',
                          onPressed: widget.onClose,
                          icon: const Icon(Icons.close),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: 8),
                    children: [
                      _SectionHeader(
                        title: 'SAVED COMMANDS',
                        action: IconButton(
                          tooltip: 'Add command',
                          visualDensity: VisualDensity.compact,
                          iconSize: 18,
                          onPressed: _addCommand,
                          icon: const Icon(Icons.add),
                        ),
                      ),
                      if (saved.isEmpty)
                        _EmptyHint(
                          _query.isEmpty
                              ? 'No saved commands yet.'
                              : 'Nothing matches "$_query".',
                        ),
                      for (final command in saved)
                        _swipeToDelete(
                          key: ValueKey('saved-swipe-${command.id}'),
                          onDelete: () => _deleteSaved(command),
                          child: _CommandTile(
                            key: ValueKey('saved-${command.id}'),
                            title: command.displayName,
                            subtitle: command.isScript
                                ? command.scriptPath
                                : command.label.trim().isEmpty
                                ? null
                                : command.command,
                            icon: command.isScript
                                ? Icons.description_outlined
                                : iconForCommand(command.command),
                            iconColor: command.color == null
                                ? null
                                : Color(command.color!),
                            // Only commands that run on tap get a mark.
                            trailing: command.runImmediately
                                ? Icons.play_arrow_rounded
                                : null,
                            onTap: () => _activateSaved(command),
                            onMenu: (pos) => _showSavedMenu(command, pos),
                          ),
                        ),
                      const SizedBox(height: 8),
                      _SectionHeader(
                        title: 'RECENT COMMANDS',
                        action: store.history.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Clear history',
                                visualDensity: VisualDensity.compact,
                                iconSize: 18,
                                onPressed: store.clearHistory,
                                icon: const Icon(Icons.delete_sweep_outlined),
                              ),
                      ),
                      if (history.isEmpty)
                        _EmptyHint(
                          _query.isEmpty
                              ? 'Commands you run will appear here.'
                              : 'Nothing matches "$_query".',
                        ),
                      for (final command in history)
                        _swipeToDelete(
                          key: ValueKey('history-swipe-$command'),
                          onDelete: () => _deleteHistory(command),
                          child: _CommandTile(
                            key: ValueKey('history-$command'),
                            title: command,
                            icon: iconForCommand(command),
                            muted: true,
                            onTap: () => widget.onRun(command),
                            onMenu: (pos) => _showHistoryMenu(command, pos),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: _AddButton(onPressed: _addCommand),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 6, 4),
      child: SizedBox(
        height: 30,
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            ?action,
          ],
        ),
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Text(
        text,
        style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
      ),
    );
  }
}

class _CommandTile extends StatefulWidget {
  const _CommandTile({
    super.key,
    required this.title,
    required this.icon,
    required this.onTap,
    required this.onMenu,
    this.subtitle,
    this.trailing,
    this.iconColor,
    this.muted = false,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final IconData? trailing;
  final Color? iconColor;
  final bool muted;
  final VoidCallback onTap;
  final ValueChanged<Offset> onMenu;

  @override
  State<_CommandTile> createState() => _CommandTileState();
}

class _CommandTileState extends State<_CommandTile> {
  bool _hover = false;

  bool get _isTouch => isTouchPlatform;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onSecondaryTapUp: (d) => widget.onMenu(d.globalPosition),
          onLongPressStart: (d) => widget.onMenu(d.globalPosition),
          child: Material(
            color: _hover ? AppColors.surfaceHover : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: widget.onTap,
              child: _MaybeTooltip(
                // Only useful when the text may be cut off. Never shown on
                // touch screens, where tooltips swallow the long press.
                message: widget.subtitle != null || widget.title.length > 24
                    ? (widget.subtitle ?? widget.title)
                    : '',
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        widget.icon,
                        size: 18,
                        color:
                            widget.iconColor ??
                            (widget.muted
                                ? AppColors.textMuted
                                : AppColors.accent),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.text,
                                fontSize: 14,
                                fontFamily: 'monospace',
                                fontFamilyFallback: terminalFontFallback,
                              ),
                            ),
                            if (widget.subtitle != null)
                              Text(
                                widget.subtitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.textMuted,
                                  fontSize: 12,
                                  fontFamily: 'monospace',
                                  fontFamilyFallback: terminalFontFallback,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (widget.trailing != null)
                        Icon(
                          widget.trailing,
                          size: 14,
                          color: AppColors.textMuted,
                        ),
                      if (_isTouch)
                        IconButton(
                          tooltip: null,
                          visualDensity: VisualDensity.compact,
                          iconSize: 20,
                          onPressed: () {
                            final box = context.findRenderObject() as RenderBox;
                            widget.onMenu(
                              box.localToGlobal(
                                Offset(
                                  box.size.width - 24,
                                  box.size.height / 2,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(
                            Icons.more_vert,
                            color: AppColors.textMuted,
                          ),
                        )
                      else if (_hover)
                        InkResponse(
                          radius: 14,
                          onTapUp: (d) => widget.onMenu(d.globalPosition),
                          child: const Padding(
                            padding: EdgeInsets.only(left: 6),
                            child: Icon(
                              Icons.more_horiz,
                              size: 16,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// True on phones and tablets, where there is no mouse hover.
bool get isTouchPlatform =>
    defaultTargetPlatform == TargetPlatform.android ||
    defaultTargetPlatform == TargetPlatform.iOS;

class _MaybeTooltip extends StatelessWidget {
  const _MaybeTooltip({required this.message, required this.child});

  final String message;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (message.isEmpty || isTouchPlatform) return child;
    return Tooltip(
      message: message,
      waitDuration: const Duration(milliseconds: 700),
      child: child,
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onPressed,
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: [
              CircleAvatar(
                radius: 11,
                backgroundColor: AppColors.accent,
                child: Icon(Icons.add, size: 16, color: Colors.white),
              ),
              SizedBox(width: 12),
              Text(
                'Add New Command',
                style: TextStyle(color: AppColors.text, fontSize: 14),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
