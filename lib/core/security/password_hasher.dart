import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Stored credential material. Iterations are persisted per user so the cost
/// can be raised later without invalidating existing passwords.
class PasswordHash {
  const PasswordHash({required this.hash, required this.salt, required this.iterations});

  final String hash;
  final String salt;
  final int iterations;
}

/// Password hashing with PBKDF2-HMAC-SHA256 (RFC 8018).
///
/// Dart's `crypto` package exposes HMAC-SHA256, so PBKDF2 is implemented here
/// rather than adding a native dependency that would complicate Windows builds.
abstract final class PasswordHasher {
  static const int defaultIterations = 120000;
  static const int saltBytes = 16;
  static const int keyBytes = 32;

  static PasswordHash create(
    String password, {
    int iterations = defaultIterations,
    Random? random,
  }) {
    if (password.isEmpty) {
      throw ArgumentError('password must not be empty');
    }
    final rnd = random ?? Random.secure();
    final salt = List<int>.generate(saltBytes, (_) => rnd.nextInt(256));
    final derived = _pbkdf2(utf8.encode(password), salt, iterations, keyBytes);
    return PasswordHash(
      hash: base64Encode(derived),
      salt: base64Encode(salt),
      iterations: iterations,
    );
  }

  /// Constant-time verification.
  static bool verify(String password, PasswordHash stored) {
    final salt = base64Decode(stored.salt);
    final expected = base64Decode(stored.hash);
    if (salt.isEmpty || expected.isEmpty) return false;
    final actual = _pbkdf2(utf8.encode(password), salt, stored.iterations, expected.length);
    return _constantTimeEquals(actual, expected);
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  static List<int> _pbkdf2(List<int> password, List<int> salt, int iterations, int length) {
    final hmac = Hmac(sha256, password);
    final blockCount = (length / 32).ceil();
    final output = <int>[];
    for (var block = 1; block <= blockCount; block++) {
      final blockIndex = <int>[
        (block >> 24) & 0xff,
        (block >> 16) & 0xff,
        (block >> 8) & 0xff,
        block & 0xff,
      ];
      var u = hmac.convert(<int>[...salt, ...blockIndex]).bytes;
      final t = List<int>.from(u);
      for (var i = 1; i < iterations; i++) {
        u = hmac.convert(u).bytes;
        for (var j = 0; j < t.length; j++) {
          t[j] ^= u[j];
        }
      }
      output.addAll(t);
    }
    return output.sublist(0, length);
  }
}
