
import '../../../core/database/app_database.dart';
import '../../../core/security/permissions.dart';
import '../../../core/services/audit_service.dart';
import '../../../core/utils/app_exceptions.dart';
import '../../../core/utils/folders.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/system.dart';

class NoticesRepository {
  NoticesRepository(this._db, this._audit);

  final AppDatabase _db;
  final AuditService _audit;

  Future<List<Notice>> list({String? audience, bool onlyActive = false, String? search}) async {
    final clauses = <String>[];
    final args = <Object?>[];
    if (audience != null && audience.isNotEmpty && audience != 'all') {
      clauses.add("(n.audience = 'all' OR n.audience = ?)");
      args.add(audience);
    }
    if (onlyActive) {
      clauses.add('(n.expiry_date IS NULL OR n.expiry_date >= ?)');
      args.add(nowDate());
    }
    if (search != null && search.trim().isNotEmpty) {
      clauses.add('(n.title LIKE ? OR n.body LIKE ?)');
      final like = '%${search.trim()}%';
      args.addAll(<Object?>[like, like]);
    }
    final rows = await _db.db.rawQuery(
      '''
      SELECT n.*, u.full_name AS created_by_name FROM notices n
      LEFT JOIN users u ON u.id = n.created_by
      ${clauses.isEmpty ? '' : 'WHERE ${clauses.join(' AND ')}'}
      ORDER BY n.is_pinned DESC, n.publish_date DESC, n.id DESC
      ''',
      args.isEmpty ? null : args,
    );
    return rows.map(Notice.fromMap).toList(growable: false);
  }

  Future<int> create(
    AuthContext actor, {
    required String title,
    required String body,
    String category = 'general',
    String audience = 'all',
    DateTime? publishDate,
    DateTime? expiryDate,
    bool isPinned = false,
  }) async {
    actor.require(Perm.noticesManage);
    if (title.trim().isEmpty || body.trim().isEmpty) throw const ValidationException(ValidationMsgs.required);
    if (publishDate != null && expiryDate != null && expiryDate.isBefore(publishDate)) {
      throw const ValidationException(ValidationMsgs.dateOrder);
    }
    return _db.transaction((txn) async {
      final id = await txn.insert('notices', <String, Object?>{
        'title': title.trim(),
        'body': body.trim(),
        'category': category,
        'audience': audience,
        'publish_date': Formatters.isoDate(publishDate ?? DateTime.now()),
        'expiry_date': expiryDate == null ? null : Formatters.isoDate(expiryDate),
        'is_pinned': isPinned ? 1 : 0,
        'created_by': actor.userIdOrNull,
        'created_at': nowStamp(),
        'updated_at': nowStamp(),
      });
      await _audit.log(txn, actor: actor, action: 'notice_created', entity: 'notice', entityId: id, details: title);
      return id;
    });
  }

  Future<void> update(
    AuthContext actor,
    int id, {
    required String title,
    required String body,
    required String category,
    required String audience,
    required DateTime publishDate,
    DateTime? expiryDate,
    required bool isPinned,
  }) async {
    actor.require(Perm.noticesManage);
    await _db.transaction((txn) async {
      await txn.update(
        'notices',
        <String, Object?>{
          'title': title.trim(),
          'body': body.trim(),
          'category': category,
          'audience': audience,
          'publish_date': Formatters.isoDate(publishDate),
          'expiry_date': expiryDate == null ? null : Formatters.isoDate(expiryDate),
          'is_pinned': isPinned ? 1 : 0,
          'updated_at': nowStamp(),
        },
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
      await _audit.log(txn, actor: actor, action: 'notice_updated', entity: 'notice', entityId: id);
    });
  }

  Future<void> delete(AuthContext actor, int id) async {
    actor.require(Perm.noticesManage);
    await _db.transaction((txn) async {
      await txn.delete('notices', where: 'id = ?', whereArgs: <Object?>[id]);
      await _audit.log(txn, actor: actor, action: 'notice_deleted', entity: 'notice', entityId: id);
    });
  }
}
