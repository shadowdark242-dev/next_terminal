import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:ffi/ffi.dart';
import 'package:flutter_pty/flutter_pty.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'shells.dart';

/// A Termux-like Linux environment for Android: an Alpine Linux root file
/// system started with proot, so packages can be installed with `pkg`/`apk`
/// without root.
///
/// proot comes from the Termux project and ships inside the APK as native
/// libraries (see `scripts/fetch_proot.sh`): Android only allows apps to
/// execute files from their native library folder.
class LinuxEnvironment {
  LinuxEnvironment._(this.baseDir, this.nativeLibDir);

  static const _channel = MethodChannel('next_terminal/android');
  static const _mirror = 'https://dl-cdn.alpinelinux.org/alpine/latest-stable';

  /// `<app files>/linux`
  final String baseDir;

  /// Folder with libproot.so & co.
  final String nativeLibDir;

  String get rootfs => '$baseDir/alpine';
  String get _readyMarker => '$baseDir/.rootfs-ready';
  String get _tmpDir => '$baseDir/tmp';
  String get _prootPath => '$nativeLibDir/libproot.so';

  static Future<LinuxEnvironment?> create() async {
    if (!Platform.isAndroid) return null;
    try {
      final libDir = await _channel.invokeMethod<String>('nativeLibraryDir');
      if (libDir == null) return null;
      final support = await getApplicationSupportDirectory();
      final env = LinuxEnvironment._('${support.path}/linux', libDir);
      return File(env._prootPath).existsSync() ? env : null;
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  bool get isInstalled =>
      File(_readyMarker).existsSync() &&
      File('$rootfs/etc/alpine-release').existsSync();

  ShellProfile get profile => _LinuxShellProfile(this);

  String get _noSeccompMarker => '$baseDir/.no-seccomp';

  /// Environment of the proot process itself.
  Map<String, String> prootEnvironment({bool? noSeccomp}) => {
    'PROOT_LOADER': '$nativeLibDir/libproot-loader.so',
    if (File('$nativeLibDir/libproot-loader32.so').existsSync())
      'PROOT_LOADER_32': '$nativeLibDir/libproot-loader32.so',
    'PROOT_TMP_DIR': _tmpDir,
    'LD_LIBRARY_PATH': nativeLibDir,
    // Where --link2symlink keeps the files that stand in for hard links.
    'PROOT_L2S_DIR': '$rootfs/.l2s',
    if (noSeccomp ?? File(_noSeccompMarker).existsSync())
      'PROOT_NO_SECCOMP': '1',
  };

  /// Runs when a Linux tab printed nothing for a while: checks proot in a few
  /// configurations, prints a report into the terminal and switches to a
  /// configuration that works. Returns `true` to restart the tab.
  Future<bool> diagnose(void Function(String) terminalWrite) async {
    // Everything is also collected as plain text and copied to the
    // clipboard, so the report is easy to send.
    final report = StringBuffer();
    void write(String text) {
      terminalWrite(text);
      report.write(
        text.replaceAll(RegExp(r'\x1b\[[0-9;]*m'), '').replaceAll('\r', ''),
      );
    }

    void line(String text) => write('$text\r\n');
    try {
      return await _diagnose(write, line);
    } finally {
      await Clipboard.setData(ClipboardData(text: report.toString()));
      terminalWrite(
        '\x1b[36mThe report was copied to the clipboard; paste it into a '
        'message.\x1b[0m\r\n',
      );
    }
  }

  /// Runs the diagnostics without touching any terminal, for the menu.
  /// [onProgress] receives the plain-text report so far.
  Future<String> diagnoseReport(void Function(String report) onProgress) async {
    final report = StringBuffer();
    void write(String text) {
      report.write(
        text.replaceAll(RegExp(r'\x1b\[[0-9;]*m'), '').replaceAll('\r', ''),
      );
      onProgress(report.toString());
    }

    try {
      await _diagnose(write, (text) => write('$text\r\n'));
    } catch (e) {
      write('error: $e\r\n');
    }
    return report.toString();
  }

  Future<bool> _diagnose(
    void Function(String) write,
    void Function(String) line,
  ) async {
    line('');
    line('\x1b[33mLinux is not responding. Running diagnostics...\x1b[0m');

    Future<String> sh(String cmd) async {
      try {
        final r = await Process.run('/system/bin/sh', ['-c', cmd]);
        return '${r.stdout}${r.stderr}'.trim();
      } catch (e) {
        return '$e';
      }
    }

    line(
      'device:  ${await sh('getprop ro.product.manufacturer')} '
      '${await sh('getprop ro.product.model')}, Android '
      '${await sh('getprop ro.build.version.release')} '
      '(SDK ${await sh('getprop ro.build.version.sdk')})',
    );
    line(
      'kernel:  ${await sh('uname -rm')}, page size '
      '${await sh('getconf PAGESIZE 2>/dev/null || echo ?')}',
    );
    for (final name in [
      'libproot.so',
      'libproot-loader.so',
      'libtalloc.so',
      'libandroid-shmem.so',
    ]) {
      final f = File('$nativeLibDir/$name');
      line(
        'lib:     $name ${f.existsSync() ? '${f.lengthSync()} B' : 'MISSING'}',
      );
    }
    String indent(String text) => text.replaceAll('\n', '\r\n         ');
    line('paths:   base=$baseDir');
    line('         libs=$nativeLibDir');
    line('listing: ${indent(await sh('ls -la "$rootfs" 2>&1 | head -30'))}');
    line(
      'files:   ${indent(await sh('ls -lad "$rootfs/bin/busybox" "$rootfs/usr/bin/env" "$rootfs/root" "$rootfs/lib"/* 2>&1 | head -20'))}',
    );
    final root = await checkRoot();
    line(
      'root:    ${switch (root) {
        RootStatus.granted => 'available (new Linux tabs use chroot)',
        RootStatus.denied => 'found but not granted to Next Terminal',
        RootStatus.none => 'not available',
      }}',
    );
    line(
      'rootfs:  ${isInstalled ? 'installed' : 'not installed'}, setup '
      '${File('$rootfs/var/lib/next-terminal/setup-done').existsSync() ? 'done' : 'not done'}',
    );

    Future<(int?, String)> probe(
      List<String> args, {
      required bool noSeccomp,
      Duration timeout = const Duration(seconds: 12),
    }) async {
      try {
        final process = await Process.start(
          _prootPath,
          args,
          environment: {
            ...Platform.environment,
            ...prootEnvironment(noSeccomp: noSeccomp),
          }..remove('LD_PRELOAD'),
          includeParentEnvironment: false,
          workingDirectory: baseDir,
        );
        final out = StringBuffer();
        final done = Completer<void>();
        var pending = 2;
        void finished() {
          if (--pending == 0 && !done.isCompleted) done.complete();
        }

        process.stdout
            .transform(const Utf8Decoder(allowMalformed: true))
            .listen(out.write, onDone: finished);
        process.stderr
            .transform(const Utf8Decoder(allowMalformed: true))
            .listen(out.write, onDone: finished);
        final code = await process.exitCode.timeout(
          timeout,
          onTimeout: () {
            process.kill(ProcessSignal.sigkill);
            return -999;
          },
        );
        await done.future.timeout(const Duration(seconds: 2), onTimeout: () {});
        return (code == -999 ? null : code, out.toString().trim());
      } catch (e) {
        return (null, 'failed to start: $e');
      }
    }

    String tail(String text) {
      final lines = text.split('\n');
      return lines
          .skip(lines.length > 12 ? lines.length - 12 : 0)
          .join('\r\n    ');
    }

    final tests = <(String, List<String>, bool)>[
      ('proot --version', ['--version'], false),
      (
        'busybox in rootfs',
        ['--rootfs=$rootfs', '-0', '/bin/busybox', 'echo', 'OK'],
        false,
      ),
      (
        'busybox, no seccomp',
        ['--rootfs=$rootfs', '-0', '/bin/busybox', 'echo', 'OK'],
        true,
      ),
      (
        'full options',
        [
          ..._prootArguments().takeWhile((a) => a != '/usr/bin/env'),
          '/bin/busybox',
          'echo',
          'OK',
        ],
        false,
      ),
      (
        'full options, no seccomp',
        [
          ..._prootArguments().takeWhile((a) => a != '/usr/bin/env'),
          '/bin/busybox',
          'echo',
          'OK',
        ],
        true,
      ),
    ];

    final full = _prootArguments();
    final options = full.takeWhile((a) => a != '/usr/bin/env').toList();
    final envPart = full.skipWhile((a) => a != '/usr/bin/env').toList();
    final envPrefix = envPart.takeWhile((a) => a != '/bin/sh').toList();
    tests.add((
      'env -i + sh -c',
      [...options, ...envPrefix, '/bin/sh', '-c', 'echo OK'],
      false,
    ));

    final results = <String, bool>{};
    for (final (name, args, noSeccomp) in tests) {
      line('\x1b[1mtest:\x1b[0m    $name ...');
      final (code, output) = await probe(args, noSeccomp: noSeccomp);
      final ok =
          code == 0 && (args.contains('--version') || output.contains('OK'));
      results[name] = ok;
      line(
        '    ${ok ? '\x1b[32mOK\x1b[0m' : '\x1b[31mFAILED\x1b[0m'} '
        '(exit ${code ?? 'timeout'})',
      );
      if (!ok && output.isNotEmpty) {
        line('    ${tail(_visible(output))}');
      }
    }

    // The real tab command, first as a plain process, then in a terminal.
    line('\x1b[1mtest:\x1b[0m    launch.sh, no terminal (10 s) ...');
    final (launchCode, launchOut) = await probe(
      full,
      noSeccomp: false,
      timeout: const Duration(seconds: 10),
    );
    line('    exit ${launchCode ?? 'timeout'}, output:');
    line('    ${tail(_visible(launchOut))}');
    final forkBroken = launchOut.contains("can't fork");

    line('\x1b[1mtest:\x1b[0m    launch.sh in a terminal (10 s) ...');
    line('    ${tail(_visible(await _probeInPty(full)))}');

    if (forkBroken) {
      line('');
      line(
        '\x1b[33mThis kernel breaks proot: programs inside cannot start other '
        'programs ("can\'t fork").\x1b[0m',
      );
      line(
        root == RootStatus.granted
            ? 'Root is available: close this tab and open a new Linux tab '
                  '(+), it will use chroot.'
            : 'If the phone is rooted, allow Next Terminal in your root manager '
                  '(KernelSU: Superuser list), then open a new Linux tab.',
      );
      return false;
    }

    final normal = results['full options'] ?? false;
    final noSeccomp = results['full options, no seccomp'] ?? false;
    line('');
    if (!normal && noSeccomp) {
      await File(_noSeccompMarker).writeAsString('1');
      line(
        '\x1b[32mFound a working configuration (PROOT_NO_SECCOMP=1). '
        'Restarting...\x1b[0m',
      );
      return true;
    }
    if (normal && File(_noSeccompMarker).existsSync()) {
      await File(_noSeccompMarker).delete();
    }
    line(
      normal
          ? 'proot itself works; the shell inside is slow or waiting. Wait a bit '
                'longer or press Enter.'
          : '\x1b[31mproot does not work on this device.\x1b[0m Please send a '
                'screenshot of this report.',
    );
    return false;
  }

  List<String> _prootArguments() {
    // Mirrors proot-distro (github.com/termux/proot-distro,
    // proot_distro/commands/login/proot_cmd.py).
    final binds = <String>[
      '/dev',
      '/proc',
      '/sys',
      '/dev/urandom:/dev/random',
      if (!_exists('/dev/fd')) '/proc/self/fd:/dev/fd',
      if (!_exists('/dev/stdin')) '/proc/self/fd/0:/dev/stdin',
      if (!_exists('/dev/stdout')) '/proc/self/fd/1:/dev/stdout',
      if (!_exists('/dev/stderr')) '/proc/self/fd/2:/dev/stderr',
      '$baseDir/shm:/dev/shm',
      '$baseDir/support:/.nt',
      if (Directory('/storage').existsSync()) '/storage',
      if (Directory('/storage/emulated/0').existsSync())
        '/storage/emulated/0:/sdcard',
      // Android hides some /proc files from apps; programs such as top, ps
      // or Python's os module expect them, so provide stand-ins.
      for (final name in _fakeProcFiles.keys)
        if (!_readable('/proc/$name')) '$baseDir/fake-proc/$name:/proc/$name',
    ];

    return [
      '--kill-on-exit',
      '--link2symlink',
      '--sysvipc',
      r'--kernel-release=\Linux\localhost\6.17.0-next-terminal\#1 SMP PREEMPT_DYNAMIC\'
          '${_unameMachine ?? 'aarch64'}'
          r'\localdomain\-1\',
      '-L',
      '--change-id=0:0',
      '--rootfs=$rootfs',
      '--cwd=/root',
      for (final bind in binds) '--bind=$bind',
      '/usr/bin/env',
      '-i',
      'HOME=/root',
      'USER=root',
      'LOGNAME=root',
      'SHELL=/bin/bash',
      'LANG=C.UTF-8',
      'TERM=xterm-256color',
      'COLORTERM=truecolor',
      'TMPDIR=/tmp',
      'PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin',
      'NT_MODE=proot',
      '/bin/sh',
      '/.nt/launch.sh',
    ];
  }

  static bool _exists(String path) =>
      FileSystemEntity.typeSync(path, followLinks: false) !=
      FileSystemEntityType.notFound;

  static String? _unameMachineCache;
  static String? get _unameMachine {
    if (_unameMachineCache != null) return _unameMachineCache;
    try {
      final r = Process.runSync('/system/bin/uname', ['-m']);
      _unameMachineCache = (r.stdout as String).trim();
    } catch (_) {}
    return _unameMachineCache;
  }

  static bool _readable(String path) {
    try {
      File(path).openSync().closeSync();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Runs before proot starts: installs the root file system on first use
  /// and refreshes the helper scripts.
  Future<void> _prepare(void Function(String) write) async {
    if (!isInstalled) {
      await install(write);
    }
    await _writeSupportFiles();
    await Directory(_tmpDir).create(recursive: true);
    await Directory('$baseDir/shm').create(recursive: true);
    try {
      await Directory('$rootfs/.l2s').create(recursive: true);
      await Directory('$rootfs/tmp').create(recursive: true);
      if (!Directory('$rootfs/root').existsSync()) {
        await Directory('$rootfs/root').create(recursive: true);
        chmod('$rootfs/root', 0x1c0); // 0700
      }
      chmod('$rootfs/tmp', 0x3ff); // 1777
    } on FileSystemException {
      // Owned by root after chroot sessions; launch.sh creates what is missing.
    }

    final root = await checkRoot();
    useRoot = root == RootStatus.granted;
    switch (root) {
      case RootStatus.granted:
        write('\x1b[90m[Linux: root mode (chroot)]\x1b[0m\r\n');
      case RootStatus.denied:
        write(
          '\x1b[90m[Linux: proot mode. Root was found but not granted; allow '
          'Next Terminal in your root manager (KernelSU: Superuser list) to '
          'use the faster chroot mode.]\x1b[0m\r\n',
        );
      case RootStatus.none:
        break;
    }
  }

  /// Whether the current/next Linux tab runs with root (chroot) instead of
  /// proot. Decided in [_prepare] on every start.
  bool useRoot = false;

  /// Checks for working root (`su`). Root managers may show a prompt, so this
  /// waits a while for an answer.
  static Future<RootStatus> checkRoot() async {
    Process process;
    try {
      process = await Process.start('su', ['-c', 'id -u']);
    } on ProcessException {
      return RootStatus.none;
    }
    final out = StringBuffer();
    final sub = process.stdout.transform(utf8.decoder).listen(out.write);
    process.stderr.drain<void>();
    final code = await process.exitCode.timeout(
      const Duration(seconds: 20),
      onTimeout: () {
        process.kill(ProcessSignal.sigkill);
        return -1;
      },
    );
    await sub.cancel();
    if (code == 0 && out.toString().trim() == '0') return RootStatus.granted;
    return RootStatus.denied;
  }

  /// Arguments for `su` in root mode.
  List<String> get _chrootArguments => [
    '-c',
    '/system/bin/sh $baseDir/support/chroot.sh $rootfs $baseDir',
  ];

  /// Removes the Linux environment (all installed packages and files in it).
  Future<void> uninstall() async {
    final dir = Directory(baseDir);
    if (await checkRoot() == RootStatus.granted) {
      // Files created in chroot mode belong to root. Unmount anything still
      // mounted below the root file system first, so that deleting it can
      // never reach into shared storage, then delete as root.
      final script =
          '''
for m in \$(cut -d' ' -f2 /proc/mounts | grep "^$rootfs/" | sort -r); do
  umount -l "\$m"
done
if cut -d' ' -f2 /proc/mounts | grep -q "^$rootfs/"; then
  echo "still mounted" >&2
  exit 1
fi
rm -rf "$baseDir"
''';
      final result = await Process.run('su', ['-c', script]);
      if (result.exitCode != 0) {
        throw StateError(
          'Could not remove the Linux environment: ${result.stderr}',
        );
      }
      return;
    }
    if (await dir.exists()) {
      // proot's link2symlink may leave read-only folders behind.
      await Process.run('/system/bin/chmod', ['-R', 'u+rwx', baseDir]);
      await dir.delete(recursive: true);
    }
  }

  Future<void> install(void Function(String) write) async {
    void line(String text) => write('$text\r\n');
    void step(String text) => line('\x1b[1;34m==>\x1b[0m $text');

    line('');
    line('\x1b[1mSetting up the Linux environment (Alpine Linux)\x1b[0m');
    line('This happens only once and needs an internet connection.');
    line('');

    final arch = await _alpineArch();
    step('Looking up the latest Alpine Linux for $arch...');
    final release = await _latestRootfs(arch);
    line('    ${release.file} (${_formatSize(release.size)})');

    step('Downloading...');
    final bytes = await _download(
      '$_mirror/releases/$arch/${release.file}',
      release.size,
      (percent) => write('\r    $percent%  '),
    );
    line('');

    final digest = sha256.convert(bytes).toString();
    if (release.sha256.isNotEmpty && digest != release.sha256) {
      throw StateError('Checksum mismatch for ${release.file}');
    }

    step('Unpacking...');
    final rootDir = Directory(rootfs);
    if (await rootDir.exists()) {
      await Process.run('/system/bin/chmod', ['-R', 'u+rwx', rootfs]);
      await rootDir.delete(recursive: true);
    }
    await rootDir.create(recursive: true);
    await extractTarGz(bytes, rootfs);

    await _writeSupportFiles();
    await File(_readyMarker).writeAsString(release.file);
    step('Done. Starting Linux...');
    line(
      '\x1b[90m    (if nothing happens within 10 seconds, diagnostics run '
      'automatically)\x1b[0m',
    );
    line('');
  }

  /// Writes the helper files into `<base>/support`, which is mounted at
  /// `/.nt` inside Linux; launch.sh installs them from there. Writing them
  /// into the root file system directly fails once root (chroot mode) owns
  /// those folders.
  Future<void> _writeSupportFiles() async {
    final dir = Directory('$baseDir/support');
    await dir.create(recursive: true);
    final files = <String, String>{
      'resolv.conf': 'nameserver 8.8.8.8\nnameserver 1.1.1.1\n',
      'hosts': '127.0.0.1 localhost\n::1 localhost ip6-localhost\n',
      for (final name in [
        'profile.sh',
        'pkg',
        'setup.sh',
        'launch.sh',
        'chroot.sh',
      ])
        name: await rootBundle.loadString('assets/linux/$name'),
    };
    for (final entry in files.entries) {
      final path = '${dir.path}/${entry.key}';
      await File(path).writeAsString(entry.value);
      chmod(
        path,
        entry.key.endsWith('.conf') || entry.key == 'hosts' ? 0x1a4 : 0x1ed,
      );
    }

    for (final entry in _fakeProcFiles.entries) {
      final file = File('$baseDir/fake-proc/${entry.key}');
      await file.parent.create(recursive: true);
      await file.writeAsString(entry.value);
    }
  }

  static Future<String> _alpineArch() async {
    final result = await Process.run('/system/bin/uname', ['-m']);
    final machine = (result.stdout as String).trim();
    switch (machine) {
      case 'aarch64':
      case 'arm64':
        return 'aarch64';
      case 'armv7l':
      case 'armv8l':
      case 'arm':
        return 'armv7';
      case 'x86_64':
        return 'x86_64';
      case 'i686':
      case 'i386':
        return 'x86';
    }
    throw UnsupportedError('Unsupported CPU architecture: $machine');
  }

  static Future<AlpineRelease> _latestRootfs(String arch) async {
    final client = HttpClient();
    try {
      final request = await client.getUrl(
        Uri.parse('$_mirror/releases/$arch/latest-releases.yaml'),
      );
      final response = await request.close();
      if (response.statusCode != 200) {
        throw HttpException('HTTP ${response.statusCode}');
      }
      final yaml = await response.transform(utf8.decoder).join();
      return parseLatestReleases(yaml);
    } finally {
      client.close();
    }
  }

  /// Finds the minirootfs entry in Alpine's `latest-releases.yaml`.
  static AlpineRelease parseLatestReleases(String yaml) {
    final entries = yaml.split(RegExp(r'^-', multiLine: true));
    for (final entry in entries) {
      if (!entry.contains('flavor: alpine-minirootfs')) continue;
      String? field(String name) => RegExp(
        '^\\s*$name:\\s*(\\S+)\\s*\$',
        multiLine: true,
      ).firstMatch(entry)?.group(1);
      final file = field('file');
      if (file == null) continue;
      return AlpineRelease(
        file: file,
        sha256: field('sha256') ?? '',
        size: int.tryParse(field('size') ?? '') ?? 0,
      );
    }
    throw const FormatException('No minirootfs in latest-releases.yaml');
  }

  static Future<Uint8List> _download(
    String url,
    int expectedSize,
    void Function(int percent) onProgress,
  ) async {
    final client = HttpClient();
    try {
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close();
      if (response.statusCode != 200) {
        throw HttpException('HTTP ${response.statusCode} for $url');
      }
      final total = response.contentLength > 0
          ? response.contentLength
          : expectedSize;
      final builder = BytesBuilder(copy: false);
      var lastPercent = -1;
      await for (final chunk in response) {
        builder.add(chunk);
        if (total > 0) {
          final percent = (builder.length * 100 ~/ total).clamp(0, 100);
          if (percent != lastPercent) {
            lastPercent = percent;
            onProgress(percent);
          }
        }
      }
      return builder.takeBytes();
    } finally {
      client.close();
    }
  }

  /// Makes control characters visible in a report.
  static String _visible(String text) => text
      .replaceAll('\x1b', '^[')
      .replaceAll('\x07', '^G')
      .replaceAll('\r', '');

  /// Runs the Linux tab's command in a pseudo terminal, exactly like a tab,
  /// and returns what it printed within [seconds].
  Future<String> _probeInPty(List<String> args, {int seconds = 10}) async {
    final out = StringBuffer();
    Pty? pty;
    try {
      final support = Directory(baseDir).parent.path;
      pty = Pty.start(
        _prootPath,
        arguments: args,
        workingDirectory: baseDir,
        environment: {
          ...Platform.environment,
          'TERM': 'xterm-256color',
          'COLORTERM': 'truecolor',
          'HOME': support,
          ...prootEnvironment(),
        }..remove('LD_PRELOAD'),
        rows: 24,
        columns: 80,
      );
      final sub = pty.output
          .cast<List<int>>()
          .transform(const Utf8Decoder(allowMalformed: true))
          .listen(out.write);
      var exited = false;
      unawaited(
        pty.exitCode.then((code) {
          exited = true;
          out.write('\n[exit $code]');
        }),
      );
      for (var i = 0; i < seconds * 10 && !exited; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      if (!exited) out.write('\n[still running after ${seconds}s]');
      await sub.cancel();
    } catch (e) {
      out.write('failed to start: $e');
    } finally {
      pty?.kill(ProcessSignal.sigkill);
    }
    return out.toString().trim();
  }

  static String _formatSize(int bytes) =>
      bytes <= 0 ? '?' : '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

class _LinuxShellProfile extends ShellProfile {
  _LinuxShellProfile(this.linux)
    : super(
        id: 'alpine',
        name: 'Linux (Alpine)',
        executable: linux._prootPath,
        workingDirectory: linux.baseDir,
        prepare: linux._prepare,
        onStartTimeout: linux.diagnose,
        unsetEnvironment: const {'LD_PRELOAD'},
        // launch.sh sets this title first thing.
        readyMarker: '\x1b]0;Linux (Alpine)\x07',
        startTimeout: const Duration(seconds: 10),
      );

  final LinuxEnvironment linux;

  // Computed on every start: root mode, storage binds and proot options can
  // change between starts.
  @override
  String get executable => linux.useRoot ? 'su' : linux._prootPath;

  @override
  List<String> get arguments =>
      linux.useRoot ? linux._chrootArguments : linux._prootArguments();

  @override
  Map<String, String> get environment =>
      linux.useRoot ? const {} : linux.prootEnvironment();

  @override
  Future<bool> Function(void Function(String text) write)? get onStartTimeout =>
      linux.useRoot ? null : linux.diagnose;
}

enum RootStatus { granted, denied, none }

class AlpineRelease {
  const AlpineRelease({
    required this.file,
    required this.sha256,
    required this.size,
  });

  final String file;
  final String sha256;
  final int size;
}

/// Extracts a .tar.gz into [destination], keeping symlinks, hard links and
/// file permissions (Dart's File API cannot set permissions, so libc chmod is
/// used through FFI).
Future<void> extractTarGz(List<int> bytes, String destination) async {
  final archive = TarDecoder().decodeBytes(
    const GZipDecoder().decodeBytes(bytes),
  );
  final hardLinks = <ArchiveFile>[];
  final root = Directory(destination).absolute.path;

  String target(String name) {
    final normalized = name.startsWith('./') ? name.substring(2) : name;
    final path = '$root/$normalized';
    // Refuse entries that would escape the destination.
    if (normalized.split('/').contains('..')) {
      throw FormatException('Unsafe path in archive: $name');
    }
    return path.endsWith('/') ? path.substring(0, path.length - 1) : path;
  }

  for (final entry in archive) {
    final path = target(entry.name);
    if (path == root) continue;
    if (entry.isHardLink) {
      hardLinks.add(entry);
    } else if (entry.isSymbolicLink) {
      await Directory(File(path).parent.path).create(recursive: true);
      final link = Link(path);
      if (await link.exists()) await link.delete();
      await link.create(entry.symbolicLink!);
    } else if (entry.isDirectory) {
      await Directory(path).create(recursive: true);
      chmod(path, entry.mode & 0xfff);
    } else {
      final file = File(path);
      await file.parent.create(recursive: true);
      await file.writeAsBytes(entry.readBytes() ?? const []);
      chmod(path, entry.mode & 0xfff);
    }
  }

  for (final entry in hardLinks) {
    final path = target(entry.name);
    final linkTarget = entry.symbolicLink!;
    final source = linkTarget.startsWith('/')
        ? target(linkTarget.substring(1))
        : '${File(path).parent.path}/$linkTarget';
    // Android does not allow hard links in app storage; copy instead.
    final copy = File(source).existsSync()
        ? File(source)
        : File(target(linkTarget));
    if (copy.existsSync()) {
      await copy.copy(path);
      chmod(path, entry.mode & 0xfff);
    }
  }
}

typedef _ChmodNative = Int32 Function(Pointer<Utf8>, Uint32);
typedef _ChmodDart = int Function(Pointer<Utf8>, int);

final _ChmodDart? _chmod = () {
  try {
    return DynamicLibrary.process().lookupFunction<_ChmodNative, _ChmodDart>(
      'chmod',
    );
  } catch (_) {
    try {
      return DynamicLibrary.open('libc.so')
          .lookupFunction<_ChmodNative, _ChmodDart>('chmod');
    } catch (_) {
      return null;
    }
  }
}();

/// Sets Unix permissions; ignores failures.
void chmod(String path, int mode) {
  final fn = _chmod;
  if (fn == null) return;
  final native = path.toNativeUtf8();
  try {
    fn(native, mode);
  } finally {
    malloc.free(native);
  }
}

/// Stand-ins for /proc files Android hides from apps (same idea as
/// Termux's proot-distro).
const _fakeProcFiles = <String, String>{
  'loadavg': '0.12 0.07 0.02 2/165 765\n',
  'stat':
      'cpu  1957 0 2877 93280 262 342 254 87 0 0\n'
      'cpu0 31 0 226 12027 82 10 4 9 0 0\n'
      'intr 63361 0 9 0 0 0 0 3 0 1 0 0 0 0 0 0 0 0 0 0 0 0 0 0\n'
      'ctxt 38014093\n'
      'btime 1694292441\n'
      'processes 26442\n'
      'procs_running 1\n'
      'procs_blocked 0\n'
      'softirq 75663 0 5903 6 25375 10774 0 243 11685 0 21677\n',
  'uptime': '124.08 932.80\n',
  'version': 'Linux version 6.1.0-next-terminal (proot) #1 SMP PREEMPT\n',
  'vmstat':
      'nr_free_pages 1743136\n'
      'nr_zone_inactive_anon 179281\n'
      'nr_zone_active_anon 7183\n'
      'nr_zone_inactive_file 22858\n'
      'nr_zone_active_file 51328\n'
      'nr_mlock 0\n'
      'pgpgin 198\n'
      'pgpgout 0\n',
};
