import 'package:sqflite_common/sqlite_api.dart';

import '../../shared/models/map_utils.dart';

/// Generates human-readable document numbers (`ADM-2026-0001`) from the
/// `counters` table. Must be called inside the transaction that stores the
/// document, so numbers can never be handed out twice.
abstract final class SequenceService {
  static Future<String> next(
    Transaction txn, {
    required String key,
    required String prefix,
    int width = 4,
    DateTime? at,
  }) async {
    final year = (at ?? DateTime.now()).year;
    final scopedKey = '$key:$year';
    final rows = await txn.query('counters', where: 'key = ?', whereArgs: <Object?>[scopedKey]);
    final nextValue = rows.isEmpty ? 1 : asInt(rows.first['value']) + 1;
    if (rows.isEmpty) {
      await txn.insert('counters', <String, Object?>{'key': scopedKey, 'value': nextValue});
    } else {
      await txn.update(
        'counters',
        <String, Object?>{'value': nextValue},
        where: 'key = ?',
        whereArgs: <Object?>[scopedKey],
      );
    }
    return '$prefix-$year-${nextValue.toString().padLeft(width, '0')}';
  }

  /// Peeks the next value without consuming it (used to preview admission nos).
  static Future<int> peek(Transaction txn, {required String key, DateTime? at}) async {
    final year = (at ?? DateTime.now()).year;
    final rows = await txn.query('counters', where: 'key = ?', whereArgs: <Object?>['$key:$year']);
    return rows.isEmpty ? 1 : asInt(rows.first['value']) + 1;
  }
}
