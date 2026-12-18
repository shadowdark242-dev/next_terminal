import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../services/command_store.dart';
import 'app_theme.dart';

/// Shows the settings. Returns the chosen scrollback limit when the user
/// pressed Save, or null when the dialog was cancelled.
Future<int?> showSettingsDialog(BuildContext context, CommandStore store) {
  return showDialog<int>(
    context: context,
    builder: (context) => _SettingsDialog(initial: store.scrollbackLines),
  );
}

class _SettingsDialog extends StatefulWidget {
  const _SettingsDialog({required this.initial});

  final int initial;

  @override
  State<_SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<_SettingsDialog> {
  static const _presets = [1000, 5000, 10000, 50000, 100000];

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
              : () => Navigator.of(context).pop(_value),
          child: const Text('Save'),
        ),
      ],
    );
  }

  String _format(int value) =>
      value >= 1000 ? '${value ~/ 1000},000' : value.toString();
}
