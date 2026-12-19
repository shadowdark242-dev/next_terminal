import 'dart:io';

import 'package:flutter/services.dart';

/// Shared storage (/sdcard) access on Android, similar to Termux's
/// `termux-setup-storage`.
class AndroidStorage {
  const AndroidStorage();

  static const _channel = MethodChannel('next_terminal/android');

  Future<bool> hasAccess() async {
    if (!Platform.isAndroid) return true;
    try {
      return await _channel.invokeMethod<bool>('hasStorageAccess') ?? false;
    } on PlatformException {
      return false;
    }
  }

  /// Opens the system permission screen. The result is not returned:
  /// call [hasAccess] again when the app is resumed.
  Future<void> requestAccess() async {
    if (!Platform.isAndroid) return;
    await _channel.invokeMethod<void>('requestStorageAccess');
  }

  Future<void> openAppSettings() async {
    if (!Platform.isAndroid) return;
    await _channel.invokeMethod<void>('openAppSettings');
  }

  /// Creates `~/storage/shared`, `~/storage/downloads`, ... symlinks that
  /// point into shared storage, so it is easy to reach from the shell.
  Future<void> createLinks(String home) async {
    final root =
        await _channel.invokeMethod<String>('externalStoragePath') ??
        '/storage/emulated/0';
    final dir = Directory('$home/storage');
    await dir.create(recursive: true);
    final links = {
      'shared': root,
      'downloads': '$root/Download',
      'documents': '$root/Documents',
      'dcim': '$root/DCIM',
      'pictures': '$root/Pictures',
      'music': '$root/Music',
      'movies': '$root/Movies',
    };
    for (final entry in links.entries) {
      final link = Link('${dir.path}/${entry.key}');
      try {
        if (await link.exists()) {
          if (await link.target() == entry.value) continue;
          await link.delete();
        }
        await link.create(entry.value);
      } catch (_) {
        // Not fatal: the folder can still be reached by its full path.
      }
    }
  }
}
