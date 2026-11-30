import 'package:material_ui/material_ui.dart';

import '../models/saved_command.dart';
import 'app_theme.dart';

/// Shows a dialog to create or edit a saved command.
/// Returns `null` when the user cancels.
Future<SavedCommand?> showCommandEditor(
  BuildContext context, {
  SavedCommand? existing,
  String initialCommand = '',
}) {
  return showDialog<SavedCommand>(
    context: context,
    builder: (context) => _CommandEditorDialog(
      existing: existing,
      initialCommand: initialCommand,
    ),
  );
}

class _CommandEditorDialog extends StatefulWidget {
  const _CommandEditorDialog({this.existing, this.initialCommand = ''});

  final SavedCommand? existing;
  final String initialCommand;

  @override
  State<_CommandEditorDialog> createState() => _CommandEditorDialogState();
}

class _CommandEditorDialogState extends State<_CommandEditorDialog> {
  late final TextEditingController _command;
  late final TextEditingController _label;
  late bool _runImmediately;

  @override
  void initState() {
    super.initState();
    _command = TextEditingController(
      text: widget.existing?.command ?? widget.initialCommand,
    );
    _label = TextEditingController(text: widget.existing?.label ?? '');
    _runImmediately = widget.existing?.runImmediately ?? true;
  }

  @override
  void dispose() {
    _command.dispose();
    _label.dispose();
    super.dispose();
  }

  void _submit() {
    final command = _command.text.trimRight();
    if (command.trim().isEmpty) return;
    final existing = widget.existing;
    final result = existing != null
        ? existing.copyWith(
            command: command,
            label: _label.text.trim(),
            runImmediately: _runImmediately,
          )
        : SavedCommand(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            command: command,
            label: _label.text.trim(),
            runImmediately: _runImmediately,
          );
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return AlertDialog(
      title: Text(isEdit ? 'Edit command' : 'Add new command'),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _command,
              autofocus: true,
              minLines: 1,
              maxLines: 6,
              style: const TextStyle(fontFamily: 'monospace'),
              decoration: const InputDecoration(
                labelText: 'Command',
                hintText: 'git pull --rebase',
              ),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _label,
              decoration: const InputDecoration(
                labelText: 'Name (optional)',
                hintText: 'Update repository',
              ),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _runImmediately,
              onChanged: (value) => setState(() => _runImmediately = value),
              title: const Text('Run immediately'),
              subtitle: const Text(
                'Off: the command is only typed so you can edit it first.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(isEdit ? 'Save' : 'Add'),
        ),
      ],
    );
  }
}
