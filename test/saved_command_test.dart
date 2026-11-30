import 'package:flutter_test/flutter_test.dart';
import 'package:next_terminal/src/models/saved_command.dart';

void main() {
  test('round-trips through JSON', () {
    final command = SavedCommand(
      id: '42',
      command: 'git status',
      label: 'Status',
      runImmediately: false,
    );
    final copy = SavedCommand.fromJson(command.toJson());
    expect(copy.id, '42');
    expect(copy.command, 'git status');
    expect(copy.label, 'Status');
    expect(copy.runImmediately, isFalse);
  });

  test('display name falls back to the command', () {
    expect(SavedCommand(id: '1', command: 'ls -la').displayName, 'ls -la');
    expect(
      SavedCommand(id: '1', command: 'ls -la', label: 'List').displayName,
      'List',
    );
  });

  test('commands are inserted, not run, by default', () {
    expect(SavedCommand(id: '1', command: 'ls').runImmediately, isFalse);
    expect(
      SavedCommand.fromJson({'id': '1', 'command': 'ls'}).runImmediately,
      isFalse,
    );
  });

  test('icon color round-trips and can be cleared', () {
    final c = SavedCommand(id: '1', command: 'ls', color: 0xFF39FF14);
    expect(SavedCommand.fromJson(c.toJson()).color, 0xFF39FF14);
    expect(c.copyWith(color: () => null).color, isNull);
    expect(c.copyWith(label: 'x').color, 0xFF39FF14);
  });

  test('script items round-trip and show the file name', () {
    final c = SavedCommand(
      id: '1',
      command: '/opt/x/deploy.sh',
      scriptPath: '/opt/x/deploy.sh',
      scriptInFolder: false,
    );
    final copy = SavedCommand.fromJson(c.toJson());
    expect(copy.isScript, isTrue);
    expect(copy.scriptInFolder, isFalse);
    expect(copy.displayName, 'deploy.sh');
    expect(c.copyWith(scriptPath: () => null).isScript, isFalse);
  });
}
