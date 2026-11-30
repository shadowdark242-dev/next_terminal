import 'package:material_ui/material_ui.dart';

import '../models/saved_command.dart';
import 'app_theme.dart';
import 'color_picker.dart';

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

/// Examples in empty fields must not look like real input.
const _hintStyle = TextStyle(color: Color(0x668B93A1));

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
  Color? _color;

  @override
  void initState() {
    super.initState();
    _command = TextEditingController(
      text: widget.existing?.command ?? widget.initialCommand,
    );
    _label = TextEditingController(text: widget.existing?.label ?? '');
    _runImmediately = widget.existing?.runImmediately ?? false;
    final color = widget.existing?.color;
    _color = color == null ? null : Color(color);
  }

  @override
  void dispose() {
    _command.dispose();
    _label.dispose();
    super.dispose();
  }

  Future<void> _pickColor() async {
    var picked = _color;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          scrollable: true,
          title: const Text('Icon color'),
          content: SizedBox(
            width: 420,
            child: IconColorPicker(
              value: picked,
              onChanged: (color) => setDialogState(() => picked = color),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) setState(() => _color = picked);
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
            color: () => _color?.toARGB32(),
          )
        : SavedCommand(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            command: command,
            label: _label.text.trim(),
            runImmediately: _runImmediately,
            color: _color?.toARGB32(),
          );
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return AlertDialog(
      // Lets the dialog scroll when the on-screen keyboard takes space.
      scrollable: true,
      title: Row(
        children: [
          Expanded(child: Text(isEdit ? 'Edit command' : 'Add new command')),
          // Compact color choice: tap the dot to open the palettes.
          Tooltip(
            message: 'Icon color',
            child: InkResponse(
              onTap: _pickColor,
              radius: 24,
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _color ?? AppColors.accent,
                  border: Border.all(color: AppColors.text, width: 2),
                ),
                child: const Icon(
                  Icons.palette_outlined,
                  size: 16,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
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
              maxLines: 5,
              style: const TextStyle(fontFamily: 'monospace'),
              decoration: const InputDecoration(
                labelText: 'Command',
                hintText: 'git pull --rebase',
                hintStyle: _hintStyle,
              ),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _label,
              decoration: const InputDecoration(
                labelText: 'Name (optional)',
                hintText: 'Update repository',
                hintStyle: _hintStyle,
              ),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _runImmediately,
              onChanged: (value) => setState(() => _runImmediately = value),
              title: const Text('Run on tap'),
              subtitle: const Text(
                'Off: tapping only types the command, you press Enter.',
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
        FilledButton(onPressed: _submit, child: Text(isEdit ? 'Save' : 'Add')),
      ],
    );
  }
}
