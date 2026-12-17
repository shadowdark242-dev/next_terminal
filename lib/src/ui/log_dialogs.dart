import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../services/app_log.dart';
import '../terminal/terminal_session.dart';
import 'app_theme.dart';

const _mono = TextStyle(
  fontFamily: 'monospace',
  fontFamilyFallback: terminalFontFallback,
  fontSize: 12,
);

/// Shows the in-app log: app errors, input diagnostics and the state of the
/// current tab.
Future<void> showLogDialog(BuildContext context, TerminalSession? session) {
  return showDialog<void>(
    context: context,
    builder: (context) => _LogDialog(session: session),
  );
}

class _LogDialog extends StatelessWidget {
  const _LogDialog({required this.session});

  final TerminalSession? session;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppLog.instance,
      builder: (context, _) {
        final log = AppLog.instance.text;
        final text = [
          if (session != null) session!.diagnostics(includeTrace: false),
          '--- log ---',
          log.isEmpty ? '(empty)' : log,
        ].join('\n');
        return AlertDialog(
          title: const Text('Log'),
          content: SizedBox(
            width: 680,
            height: 440,
            child: SingleChildScrollView(
              reverse: true,
              child: SelectableText(text, style: _mono),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: text));
                ScaffoldMessenger.of(context)
                    .showSnackBar(const SnackBar(content: Text('Log copied')));
              },
              child: const Text('Copy'),
            ),
            TextButton(
              onPressed: AppLog.instance.clear,
              child: const Text('Clear'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }
}
