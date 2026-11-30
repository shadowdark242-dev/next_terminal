import 'package:flutter_test/flutter_test.dart';
import 'package:next_terminal/src/models/saved_command.dart';
import 'package:next_terminal/src/services/command_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('seeds default commands on first launch', () async {
    final store = await CommandStore.load();
    expect(store.saved, isNotEmpty);
  });

  test('history is deduplicated and most recent first', () async {
    final store = await CommandStore.load();
    store.addToHistory('ls');
    store.addToHistory('pwd');
    store.addToHistory('ls');
    store.addToHistory('   ');
    expect(store.history, ['ls', 'pwd']);
  });

  test('saved commands persist between loads', () async {
    final store = await CommandStore.load();
    store.addCommand(SavedCommand(id: 'x', command: 'docker ps'));
    final reloaded = await CommandStore.load();
    expect(reloaded.saved.map((c) => c.command), contains('docker ps'));
  });

  test('reorder moves an item', () async {
    final store = await CommandStore.load();
    final first = store.saved.first;
    store.reorderCommand(0, 2);
    expect(store.saved[1].id, first.id);
  });
}
