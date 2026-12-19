import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../services/command_store.dart';
import 'app_theme.dart';

class SettingsResult {
  const SettingsResult({
    required this.scrollback,
    required this.forwardClicks,
    required this.conptyPassthrough,
  });

  final int scrollback;
  final bool forwardClicks;
  final bool conptyPassthrough;
}

/// Shows the settings. Returns the new values when the user pressed Save, or
/// null when the dialog was cancelled.
Future<SettingsResult?> showSettingsDialog(
  BuildContext context,
  CommandStore store,
) {
  return showDialog<SettingsResult>(
    context: context,
    builder: (context) => _SettingsDialog(
      initial: store.scrollbackLines,
      forwardClicks: store.forwardClicks,
      conptyPassthrough: store.conptyPassthrough,
    ),
  );
}

class _SettingsDialog extends StatefulWidget {
  const _SettingsDialog({
    required this.initial,
    required this.forwardClicks,
    required this.conptyPassthrough,
  });

  final int initial;
  final bool forwardClicks;
  final bool conptyPassthrough;

  @override
  State<_SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<_SettingsDialog> {
  static const _presets = [1000, 5000, 10000, 50000, 100000];

  late bool _forwardClicks = widget.forwardClicks;
  late bool _passthrough = widget.conptyPassthrough;

  late final TextEditingController _controller = TextEditingController(
    text: widget.initial.toString(),
  );

  int? get _value {
    final parsed = int.tryParse(_controller.text.trim());
    if (parsed == null) return null;
    return parsed.clamp(CommandStore.scrollbackMin, CommandStore.scrollbackMax);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = int.tryParse(_controller.text.trim());
    return AlertDialog(
      title: const Text('Settings'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Scrollback limit',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              const Text(
                'How many lines of history each tab keeps above the screen. '
                'More lines use more memory.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final preset in _presets)
                    ChoiceChip(
                      label: Text(_format(preset)),
                      selected: current == preset,
                      onSelected: (_) =>
                          setState(() => _controller.text = preset.toString()),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _controller,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'Lines',
                  helperText:
                      '${CommandStore.scrollbackMin} to '
                      '${CommandStore.scrollbackMax}',
                ),
              ),
              if (Platform.isWindows) ...[
                const SizedBox(height: 16),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _forwardClicks,
                  onChanged: (v) => setState(() => _forwardClicks = v),
                  title: const Text('Send clicks to programs'),
                  subtitle: const Text(
                    'Lets you click things in Codex and similar programs '
                    '(for example to expand a list) even when they did not '
                    'ask for mouse reports.',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _passthrough,
                  onChanged: (v) => setState(() => _passthrough = v),
                  title: const Text('Pass-through console (experimental)'),
                  subtitle: const Text(
                    'Hands program output to the terminal unchanged, which '
                    'keeps scrollback for Codex and similar programs. '
                    'Applies to new tabs. Needs Windows 11; if the system '
                    'refuses it, the normal mode is used.',
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _value == null
              ? null
              : () => Navigator.of(context).pop(
                  SettingsResult(
                    scrollback: _value!,
                    forwardClicks: _forwardClicks,
                    conptyPassthrough: _passthrough,
                  ),
                ),
          child: const Text('Save'),
        ),
      ],
    );
  }

  String _format(int value) =>
      value >= 1000 ? '${value ~/ 1000},000' : value.toString();
}
