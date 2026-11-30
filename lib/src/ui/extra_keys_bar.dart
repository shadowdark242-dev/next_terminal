import 'package:material_ui/material_ui.dart';
import 'package:xterm/xterm.dart';

import '../terminal/terminal_session.dart';
import 'app_theme.dart';

/// A row of keys that soft keyboards on phones do not have
/// (Esc, Tab, Ctrl, arrows, ...).
class ExtraKeysBar extends StatelessWidget {
  const ExtraKeysBar({super.key, required this.session, required this.onPaste});

  final TerminalSession session;
  final VoidCallback onPaste;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        return Container(
          height: 44,
          color: AppColors.sidebar,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
            children: [
              _icon(Icons.content_paste, onPaste),
              _key('ESC', () => session.sendKey(TerminalKey.escape)),
              _key('TAB', () => session.sendKey(TerminalKey.tab)),
              _key(
                'CTRL',
                () => session.ctrlLatched = !session.ctrlLatched,
                active: session.ctrlLatched,
              ),
              _key('^C', () => session.sendRaw('\x03')),
              _icon(
                Icons.arrow_back,
                () => session.sendKey(TerminalKey.arrowLeft),
              ),
              _icon(
                Icons.arrow_upward,
                () => session.sendKey(TerminalKey.arrowUp),
              ),
              _icon(
                Icons.arrow_downward,
                () => session.sendKey(TerminalKey.arrowDown),
              ),
              _icon(
                Icons.arrow_forward,
                () => session.sendKey(TerminalKey.arrowRight),
              ),
              _key('HOME', () => session.sendKey(TerminalKey.home)),
              _key('END', () => session.sendKey(TerminalKey.end)),
              for (final c in const ['-', '/', '|', '~', '\$', '&', '>', '*'])
                _key(c, () => session.sendRaw(c)),
            ],
          ),
        );
      },
    );
  }

  Widget _key(String label, VoidCallback onTap, {bool active = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        color: active ? AppColors.accent : AppColors.surface,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minWidth: 40),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.center,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.text,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                fontFamily: 'monospace',
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _icon(IconData icon, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            child: Icon(icon, size: 18, color: AppColors.text),
          ),
        ),
      ),
    );
  }
}
