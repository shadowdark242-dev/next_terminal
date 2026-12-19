import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:next_terminal/src/ui/command_icons.dart';

void main() {
  test('picks icons by program name', () {
    expect(iconForCommand('git status'), Icons.account_tree_outlined);
    expect(iconForCommand('sudo apt update'), Icons.inventory_2_outlined);
    expect(
      iconForCommand(r'C:\Tools\docker.exe ps'),
      Icons.directions_boat_outlined,
    );
    expect(iconForCommand('something-unknown'), Icons.terminal);
  });
}
