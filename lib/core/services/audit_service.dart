import 'package:sqflite_common/sqlite_api.dart';

import '../database/app_database.dart';
import '../security/permissions.dart';
import '../utils/folders.dart';
import '../../shared/models/system.dart';
import '../../shared/models/map_utils.dart';

/// Append-only audit trail for security-relevant operations.
class AuditService {
  const AuditService(this._db);

  final AppDatabase _db;

  Future<void> log(
    DatabaseExecutor executor, {
    required AuthContext? actor,
    required String action,
    required String entity,
    Object? entityId,
    String? details,
  }) async {
    await executor.insert('audit_logs', <String, Object?>{
      'user_id': actor == null || actor.userId == 0 ? null : actor.userId,
      'username': actor?.username,
      'action': action,
      'entity': entity,
      'entity_id': entityId?.toString(),
      'details': details,
      'created_at': nowStamp(),
    });
  }

  Future<List<AuditEntry>> recent({int limit = 100, String? entity}) async {
    final where = entity == null ? '' : 'WHERE entity = ?';
    final rows = await _db.db.query(
      'audit_logs',
      where: where.isEmpty ? null : where,
      whereArgs: entity == null ? null : <Object?>[entity],
      orderBy: 'created_at DESC, id DESC',
      limit: limit,
    );
    return rows.map(AuditEntry.fromMap).toList(growable: false);
  }

  Future<List<AuditEntry>> search(String query, {int limit = 200}) async {
    final like = '%${query.trim()}%';
    final rows = await _db.db.rawQuery(
      '''
      SELECT * FROM audit_logs
      WHERE action LIKE ? OR entity LIKE ? OR username LIKE ? OR details LIKE ?
      ORDER BY created_at DESC, id DESC LIMIT ?
      ''',
      <Object?>[like, like, like, like, limit],
    );
    return rows.map(AuditEntry.fromMap).toList(growable: false);
  }
}

/// Small helper for the `asInt`-style conversions inside services.
int auditCount(List<Map<String, Object?>> rows) => rows.isEmpty ? 0 : asInt(rows.first.values.first);
