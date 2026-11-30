import 'package:material_ui/material_ui.dart';
import 'package:xterm/xterm.dart';

/// Colors shared by the whole app.
abstract final class AppColors {
  static const background = Color(0xFF1B1E24);
  static const sidebar = Color(0xFF22252C);
  static const surface = Color(0xFF2A2E36);
  static const surfaceHover = Color(0xFF323741);
  static const border = Color(0xFF353A44);
  static const text = Color(0xFFE3E6EB);
  static const textMuted = Color(0xFF8B93A1);
  static const accent = Color(0xFF4C8DFF);
  static const danger = Color(0xFFE5534B);
}

ThemeData buildAppTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.accent,
        brightness: Brightness.dark,
      ).copyWith(
        primary: AppColors.accent,
        surface: AppColors.surface,
        onSurface: AppColors.text,
        error: AppColors.danger,
      );

  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    canvasColor: AppColors.sidebar,
    dividerColor: AppColors.border,
    dialogTheme: const DialogThemeData(backgroundColor: AppColors.surface),
    popupMenuTheme: const PopupMenuThemeData(color: AppColors.surface),
    tooltipTheme: const TooltipThemeData(
      decoration: BoxDecoration(
        color: AppColors.surfaceHover,
        borderRadius: BorderRadius.all(Radius.circular(6)),
      ),
      textStyle: TextStyle(color: AppColors.text, fontSize: 12),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: AppColors.background,
      isDense: true,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(8)),
        borderSide: BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(8)),
        borderSide: BorderSide(color: AppColors.border),
      ),
    ),
  );
}

/// A calm "one dark" style palette for the terminal itself.
const terminalTheme = TerminalTheme(
  cursor: Color(0xFFB8C0CC),
  selection: Color(0x664C8DFF),
  foreground: Color(0xFFD7DAE0),
  background: AppColors.background,
  black: Color(0xFF3F4451),
  red: Color(0xFFE05561),
  green: Color(0xFF8CC265),
  yellow: Color(0xFFD18F52),
  blue: Color(0xFF4AA5F0),
  magenta: Color(0xFFC162DE),
  cyan: Color(0xFF42B3C2),
  white: Color(0xFFD7DAE0),
  brightBlack: Color(0xFF4F5666),
  brightRed: Color(0xFFFF616E),
  brightGreen: Color(0xFFA5E075),
  brightYellow: Color(0xFFF0A45D),
  brightBlue: Color(0xFF4DC4FF),
  brightMagenta: Color(0xFFDE73FF),
  brightCyan: Color(0xFF4CD1E0),
  brightWhite: Color(0xFFE6E6E6),
  searchHitBackground: Color(0xFFD18F52),
  searchHitBackgroundCurrent: Color(0xFF8CC265),
  searchHitForeground: Color(0xFF1B1E24),
);

const terminalFontFallback = [
  'Cascadia Mono',
  'Cascadia Code',
  'Consolas',
  'JetBrains Mono',
  'DejaVu Sans Mono',
  'Ubuntu Mono',
  'Liberation Mono',
  'Noto Sans Mono',
  'Droid Sans Mono',
  'monospace',
  'Noto Color Emoji',
  'Segoe UI Emoji',
];
