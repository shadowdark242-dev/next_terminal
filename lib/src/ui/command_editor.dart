import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../models/saved_command.dart';
import '../services/script_launcher.dart';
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
  late bool _isScript;
  late final TextEditingController _script;
  late bool _inFolder;

  /// Script files are a desktop feature (Windows, Linux, macOS).
  static bool get _scriptsSupported =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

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
    _isScript = widget.existing?.isScript ?? false;
    _script = TextEditingController(text: widget.existing?.scriptPath ?? '');
    _inFolder = widget.existing?.scriptInFolder ?? true;
  }

  Future<void> _browse() async {
    final file = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(
          label: 'Scripts',
          extensions: ScriptLauncher.current.extensions,
        ),
        const XTypeGroup(label: 'All files'),
      ],
    );
    if (file == null || !mounted) return;
    setState(() => _script.text = file.path);
  }

  @override
  void dispose() {
    _command.dispose();
    _label.dispose();
    _script.dispose();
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
    final script = _script.text.trim();
    final command = _isScript ? script : _command.text.trimRight();
    if (command.trim().isEmpty) return;
    final existing = widget.existing;
    final result = existing != null
        ? existing.copyWith(
            command: command,
            label: _label.text.trim(),
            runImmediately: _runImmediately,
            color: () => _color?.toARGB32(),
            scriptPath: () => _isScript ? script : null,
            scriptInFolder: _inFolder,
          )
        : SavedCommand(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            command: command,
            label: _label.text.trim(),
            runImmediately: _runImmediately,
            color: _color?.toARGB32(),
            scriptPath: _isScript ? script : null,
            scriptInFolder: _inFolder,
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
            if (_scriptsSupported) ...[
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                    value: false,
                    icon: Icon(Icons.terminal, size: 18),
                    label: Text('Command'),
                  ),
                  ButtonSegment(
                    value: true,
                    icon: Icon(Icons.description_outlined, size: 18),
                    label: Text('Script file'),
                  ),
                ],
                selected: {_isScript},
                onSelectionChanged: (value) => setState(() {
                  _isScript = value.first;
                  // Scripts are usually meant to run right away.
                  if (_isScript && widget.existing == null) {
                    _runImmediately = true;
                  }
                }),
              ),
              const SizedBox(height: 14),
            ],
            if (_isScript) ...[
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _script,
                      style: const TextStyle(fontFamily: 'monospace'),
                      decoration: InputDecoration(
                        labelText: 'Script file',
                        hintText: Platform.isWindows
                            ? r'C:\Tools\build.bat'
                            : '~/scripts/deploy.sh',
                        hintStyle: _hintStyle,
                      ),
                      onSubmitted: (_) => _submit(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: 'Browse',
                    onPressed: _browse,
                    icon: const Icon(Icons.folder_open),
                  ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _inFolder,
                onChanged: (value) => setState(() => _inFolder = value),
                title: const Text("Run in the script's folder"),
                subtitle: const Text(
                  'Runs in the current tab; the tab returns to its folder '
                  'afterwards.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
              ),
            ] else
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
              subtitle: Text(
                _isScript
                    ? 'Off: tapping only types the command that runs the '
                          'script, you press Enter.'
                    : 'Off: tapping only types the command, you press Enter.',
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
