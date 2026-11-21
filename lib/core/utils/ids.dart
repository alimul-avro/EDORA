import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Identifier and hashing helpers (no plugin dependencies, works in tests).
abstract final class Ids {
  static final Random _random = Random.secure();

  /// RFC 4122 v4 identifier, used for payment idempotency tokens and file names.
  static String uuid() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int start, int end) =>
        bytes.sublist(start, end).map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
  }

  /// Timestamped, filesystem-safe name: `edora-backup-20261121-153045.edubackup`.
  static String timestampedFileName(String prefix, String extension, {DateTime? at}) {
    final now = at ?? DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final stamp = '${now.year}${two(now.month)}${two(now.day)}-'
        '${two(now.hour)}${two(now.minute)}${two(now.second)}';
    return '$prefix-$stamp$extension';
  }

  static String sha256Hex(List<int> bytes) => sha256.convert(bytes).toString();

  static String sha256OfString(String value) => sha256Hex(utf8.encode(value));

  /// Short random code used for temporary file/dir names.
  static String shortToken([int length = 8]) {
    const alphabet = 'abcdefghijklmnopqrstuvwxyz0123456789';
    return List<String>.generate(length, (_) => alphabet[_random.nextInt(alphabet.length)]).join();
  }
}
