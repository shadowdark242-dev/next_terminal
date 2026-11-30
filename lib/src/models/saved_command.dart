/// A command the user saved to the sidebar.
class SavedCommand {
  SavedCommand({
    required this.id,
    required this.command,
    this.label = '',
    this.runImmediately = false,
    this.color,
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

  String get displayName => label.trim().isEmpty ? command : label;

  SavedCommand copyWith({
    String? command,
    String? label,
    bool? runImmediately,
    int? Function()? color,
  }) {
    return SavedCommand(
      id: id,
      command: command ?? this.command,
      label: label ?? this.label,
      runImmediately: runImmediately ?? this.runImmediately,
      color: color != null ? color() : this.color,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'command': command,
    'label': label,
    'autoRun': runImmediately,
    if (color != null) 'color': color,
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
    );
  }
}
