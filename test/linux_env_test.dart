import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:next_terminal/src/services/linux_env.dart';

void main() {
  test('parses the minirootfs entry of latest-releases.yaml', () {
    const yaml = '''
---
-
  title: "Standard"
  flavor: alpine-standard
  file: alpine-standard-3.24.4-aarch64.iso
  sha256: aaaa
  size: 123
-
  title: "Mini root filesystem"
  desc: "Minimal root filesystem."
  flavor: alpine-minirootfs
  version: 3.24.4
  file: alpine-minirootfs-3.24.4-aarch64.tar.gz
  sha256: 4b14c18f7e90a063b61462ea1462a5732c154bf6adad594974fe6487cd98a8de
  size: 4029843
''';
    final release = LinuxEnvironment.parseLatestReleases(yaml);
    expect(release.file, 'alpine-minirootfs-3.24.4-aarch64.tar.gz');
    expect(release.size, 4029843);
    expect(release.sha256, startsWith('4b14c18f'));
  });

  test(
    'extracts files, symlinks, hard links and permissions',
    () async {
      final temp = await Directory.systemTemp.createTemp('nt-extract');
      addTearDown(() => temp.delete(recursive: true));
      final src = Directory('${temp.path}/src/bin')..createSync(recursive: true);
      File('${src.path}/busybox').writeAsStringSync('#!/bin/sh\necho hi\n');
      await Process.run('chmod', ['755', '${src.path}/busybox']);
      Link('${src.path}/sh').createSync('busybox');
      await Process.run('ln', ['${src.path}/busybox', '${src.path}/hard']);
      File('${temp.path}/src/readme').writeAsStringSync('text');
      final archive = '${temp.path}/root.tar.gz';
      final tar = await Process.run(
        'tar',
        ['-czf', archive, '-C', '${temp.path}/src', '.'],
      );
      expect(tar.exitCode, 0, reason: '${tar.stderr}');

      final out = '${temp.path}/out';
      await extractTarGz(File(archive).readAsBytesSync(), out);

      expect(File('$out/readme').readAsStringSync(), 'text');
      expect(Link('$out/bin/sh').targetSync(), 'busybox');
      expect(File('$out/bin/hard').readAsStringSync(), contains('echo hi'));
      final run = await Process.run('$out/bin/sh', []);
      expect(run.stdout, 'hi\n');
      final stat = File('$out/readme').statSync();
      expect(stat.mode & 0x49, 0, reason: 'plain files stay non-executable');
    },
    skip: Platform.isLinux || Platform.isMacOS ? false : 'needs tar',
  );
}
