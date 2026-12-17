import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/app_log.dart';
import '../terminal/terminal_session.dart';
import '../version.dart';
import 'app_theme.dart';

const _issuesUrl =
    'https://github.com/shadowdark242-dev/next_terminal/issues/new';

const _mono = TextStyle(
  fontFamily: 'monospace',
  fontFamilyFallback: terminalFontFallback,
  fontSize: 12,
);

String _environmentInfo(TerminalSession? session) {
  return [
    'Next Terminal $appVersion',
    'OS: ${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
    'Dart: ${Platform.version.split(' ').first}',
    if (session != null) 'Shell: ${session.shell.name} (${session.shell.id})',
  ].join('\n');
}

/// Builds the full text of a bug report.
String buildReport({
  required String description,
  required TerminalSession? session,
  required bool includeTerminal,
}) {
  final b = StringBuffer()
    ..writeln('## What happened')
    ..writeln(
      description.trim().isEmpty ? '(no description)' : description.trim(),
    )
    ..writeln()
    ..writeln('## Environment')
    ..writeln(_environmentInfo(session));
  if (session != null) {
    b
      ..writeln()
      ..writeln('## Tab')
      ..writeln(session.diagnostics(includeTrace: includeTerminal));
  }
  b
    ..writeln()
    ..writeln('## App log')
    ..writeln(AppLog.instance.text);
  return b.toString();
}

/// Shows the in-app log with a button to report a bug.
Future<void> showLogDialog(BuildContext context, TerminalSession? session) {
  return showDialog<void>(
    context: context,
    builder: (context) => _LogDialog(session: session),
  );
}

/// Shows the bug report form directly.
Future<void> showReportDialog(BuildContext context, TerminalSession? session) {
  return showDialog<void>(
    context: context,
    builder: (context) => _ReportDialog(session: session),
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
            TextButton(
              onPressed: () {
                final navigator = Navigator.of(context);
                showReportDialog(navigator.context, session);
              },
              child: const Text('Report bug'),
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

class _ReportDialog extends StatefulWidget {
  const _ReportDialog({required this.session});

  final TerminalSession? session;

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  final _description = TextEditingController();
  bool _includeTerminal = true;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  String get _report => buildReport(
    description: _description.text,
    session: widget.session,
    includeTerminal: _includeTerminal,
  );

  Future<void> _copy({required bool openIssue}) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: _report));
    var message = 'Report copied to the clipboard';
    if (openIssue) {
      final title = _description.text.trim().split('\n').first;
      final uri = Uri.parse(_issuesUrl).replace(
        queryParameters: {
          'title': title.isEmpty ? 'Bug report' : title,
          'body':
              '${_description.text.trim()}\n\n${_environmentInfo(widget.session)}\n\n'
              'The full report (tab state, recent terminal traffic and the '
              'app log) is in my clipboard and pasted below:\n\n',
        },
      );
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      message = opened
          ? 'Report copied. Paste it into the GitHub issue (Ctrl+V)'
          : 'Report copied, but the browser could not be opened';
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Report a bug'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _description,
                minLines: 3,
                maxLines: 6,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'What went wrong? What were you doing?',
                ),
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _includeTerminal,
                onChanged: (v) => setState(() => _includeTerminal = v ?? true),
                title: const Text('Include recent terminal output'),
                subtitle: const Text(
                  'The last few KB the shell printed and you typed. It may '
                  'contain private text, so look at it before sending.',
                ),
              ),
              const Text(
                'The report is copied to the clipboard. "Open GitHub issue" '
                'opens a new issue in your browser where you paste it.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => _copy(openIssue: false),
          child: const Text('Copy report'),
        ),
        FilledButton(
          onPressed: () => _copy(openIssue: true),
          child: const Text('Open GitHub issue'),
        ),
      ],
    );
  }
}
