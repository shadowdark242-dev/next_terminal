import 'package:flutter_test/flutter_test.dart';
import 'package:next_terminal/src/services/script_launcher.dart';

void main() {
  const win = ScriptLauncher(windows: true);
  const linux = ScriptLauncher(windows: false);

  group('Windows', () {
    test('cmd calls .bat in its folder and returns', () {
      expect(
        win.command(path: r'C:\Tools\build.bat', shellId: 'cmd'),
        r'pushd "C:\Tools" && (call "C:\Tools\build.bat" & popd)',
      );
      expect(
        win.command(path: r'C:\build.cmd', shellId: 'cmd', inFolder: false),
        r'call "C:\build.cmd"',
      );
    });

    test('drive root keeps the backslash', () {
      expect(
        win.command(path: r'D:\run.bat', shellId: 'cmd'),
        r'pushd "D:\" && (call "D:\run.bat" & popd)',
      );
    });

    test('PowerShell runs .bat and .ps1 in the same console', () {
      expect(
        win.command(path: r"C:\My Tools\it's.bat", shellId: 'pwsh'),
        "Push-Location -LiteralPath 'C:\\My Tools'; "
        "try { & 'C:\\My Tools\\it''s.bat' } finally { Pop-Location }",
      );
      expect(
        win.command(
          path: r'C:\s\a.ps1',
          shellId: 'powershell',
          inFolder: false,
        ),
        'Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force; '
        "& 'C:\\s\\a.ps1'",
      );
    });

    test('cmd runs .ps1 through powershell -File', () {
      expect(
        win.command(path: r'C:\s\a.ps1', shellId: 'cmd', inFolder: false),
        r'powershell -NoProfile -ExecutionPolicy Bypass -File "C:\s\a.ps1"',
      );
    });

    test('Git Bash and WSL get POSIX paths', () {
      expect(
        win.command(path: r'C:\work\x.sh', shellId: 'gitbash', inFolder: false),
        "sh '/c/work/x.sh'",
      );
      expect(
        win.command(path: r'C:\work\x.sh', shellId: 'wsl'),
        "(cd '/mnt/c/work' && sh '/mnt/c/work/x.sh')",
      );
    });
  });

  group('Linux', () {
    test('uses the shebang interpreter in a subshell', () {
      expect(
        linux.command(
          path: "/home/u/my scripts/de'ploy.sh",
          shellId: 'bash',
          shebang: '#!/usr/bin/env bash',
        ),
        "(cd '/home/u/my scripts' && /usr/bin/env bash "
        "'/home/u/my scripts/de'\\''ploy.sh')",
      );
    });

    test('falls back to sh', () {
      expect(
        linux.command(path: '/opt/a.sh', shellId: 'zsh', inFolder: false),
        "sh '/opt/a.sh'",
      );
    });
  });
}
