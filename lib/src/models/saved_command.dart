/// A command the user saved to the sidebar.
class SavedCommand {
  SavedCommand({
    required this.id,
    required this.command,
    this.label = '',
    this.runImmediately = false,
    this.color,
    this.scriptPath,
    this.scriptInFolder = true,
  });

  final String id;

  /// The text sent to the shell.
  final String command;

  /// Optional human friendly name. When empty the command itself is shown.
  final String label;

  /// When `true` clicking the item presses Enter after inserting it.
  /// By default (`false`) the command is only typed into the prompt so it can
  /// be edited before pressing Enter.
  final bool runImmediately;

  /// Icon color as ARGB, or `null` for the theme's accent color.
  final int? color;

  /// When set, this item runs a script file (.bat, .cmd, .ps1, .sh) in the
  /// current tab instead of a typed command. The command line is built for
  /// the tab's shell at run time (see ScriptLauncher).
  final String? scriptPath;

  /// Run the script from its own folder (the tab's folder is restored).
  final bool scriptInFolder;

  bool get isScript => scriptPath != null && scriptPath!.isNotEmpty;

  String get displayName {
    if (label.trim().isNotEmpty) return label;
    if (isScript) return scriptPath!.split(RegExp(r'[\\/]')).last;
    return command;
  }

  SavedCommand copyWith({
    String? command,
    String? label,
    bool? runImmediately,
    int? Function()? color,
    String? Function()? scriptPath,
    bool? scriptInFolder,
  }) {
    return SavedCommand(
      id: id,
      command: command ?? this.command,
      label: label ?? this.label,
      runImmediately: runImmediately ?? this.runImmediately,
      color: color != null ? color() : this.color,
      scriptPath: scriptPath != null ? scriptPath() : this.scriptPath,
      scriptInFolder: scriptInFolder ?? this.scriptInFolder,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'command': command,
    'label': label,
    'autoRun': runImmediately,
    if (color != null) 'color': color,
    if (isScript) 'script': scriptPath,
    if (isScript) 'scriptInFolder': scriptInFolder,
  };

  factory SavedCommand.fromJson(Map<String, Object?> json) {
    return SavedCommand(
      id:
          json['id'] as String? ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      command: json['command'] as String? ?? '',
      label: json['label'] as String? ?? '',
      runImmediately: json['autoRun'] as bool? ?? false,
      color: json['color'] as int?,
      scriptPath: json['script'] as String?,
      scriptInFolder: json['scriptInFolder'] as bool? ?? true,
    );
  }
}
