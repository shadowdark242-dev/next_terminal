import 'src/services/app_log.dart';

import 'package:material_ui/material_ui.dart';

import 'src/services/command_store.dart';
import 'src/ui/app_theme.dart';
import 'src/ui/home_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppLog.install();
  final store = await CommandStore.load();
  runApp(NextTerminalApp(store: store));
}

class NextTerminalApp extends StatelessWidget {
  const NextTerminalApp({super.key, required this.store});

  final CommandStore store;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Next Terminal',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: HomePage(store: store),
    );
  }
}
