
import '../../../core/database/app_database.dart';
import '../../../core/security/permissions.dart';
import '../../../core/services/audit_service.dart';
import '../../../core/utils/app_exceptions.dart';
import '../../../core/utils/folders.dart';
import '../../../shared/models/map_utils.dart';
import '../../../shared/models/people.dart';

class GuardiansRepository {
  GuardiansRepository(this._db, this._audit);

  final AppDatabase _db;
  final AuditService _audit;

  Future<List<Guardian>> list({String? search}) async {
    final args = <Object?>[];
    final where = (search == null || search.trim().isEmpty)
        ? ''
        : 'WHERE g.full_name LIKE ? OR g.phone LIKE ? OR g.email LIKE ?';
    if (where.isNotEmpty) {
      final like = '%${search!.trim()}%';
      args.addAll(<Object?>[like, like, like]);
    }
    final rows = await _db.db.rawQuery(
      '''
      SELECT g.*, (SELECT COUNT(*) FROM student_guardians sg WHERE sg.guardian_id = g.id) AS linked_students
      FROM guardians g $where ORDER BY g.full_name COLLATE NOCASE
      ''',
      args.isEmpty ? null : args,
    );
    return rows.map(Guardian.fromMap).toList(growable: false);
  }

  Future<Guardian?> byId(int id) async {
    final rows = await _db.db.query('guardians', where: 'id = ?', whereArgs: <Object?>[id]);
    return rows.isEmpty ? null : Guardian.fromMap(rows.first);
  }

  Future<List<Student>> studentsOf(int guardianId) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT s.*, c.name AS class_name, sec.name AS section_name, sg.relationship
      FROM student_guardians sg
      JOIN students s ON s.id = sg.student_id
      LEFT JOIN classes c ON c.id = s.current_class_id
      LEFT JOIN sections sec ON sec.id = s.current_section_id
      WHERE sg.guardian_id = ?
      ORDER BY s.full_name
      ''',
      <Object?>[guardianId],
    );
    return rows.map(Student.fromMap).toList(growable: false);
  }

  Future<int> create(
    AuthContext actor, {
    required String fullName,
    String? relation,
    String? phone,
    String? altPhone,
    String? email,
    String? occupation,
    String? address,
    String? nationalId,
    bool isEmergency = false,
  }) async {
    actor.require(Perm.guardiansManage);
    if (fullName.trim().isEmpty) throw const ValidationException(ValidationMsgs.required);
    return _db.transaction((txn) async {
      final id = await txn.insert('guardians', <String, Object?>{
        'full_name': fullName.trim(),
        'relation': relation,
        'phone': phone,
        'alt_phone': altPhone,
        'email': email,
        'occupation': occupation,
        'address': address,
        'national_id': nationalId,
        'is_emergency': isEmergency ? 1 : 0,
        'created_at': nowStamp(),
      });
      await _audit.log(txn, actor: actor, action: 'guardian_created', entity: 'guardian', entityId: id);
      return id;
    });
  }

  Future<void> update(
    AuthContext actor,
    int id, {
    required String fullName,
    String? relation,
    String? phone,
    String? altPhone,
    String? email,
    String? occupation,
    String? address,
    String? nationalId,
    bool isEmergency = false,
  }) async {
    actor.require(Perm.guardiansManage);
    await _db.transaction((txn) async {
      await txn.update(
        'guardians',
        <String, Object?>{
          'full_name': fullName.trim(),
          'relation': relation,
          'phone': phone,
          'alt_phone': altPhone,
          'email': email,
          'occupation': occupation,
          'address': address,
          'national_id': nationalId,
          'is_emergency': isEmergency ? 1 : 0,
        },
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
      await _audit.log(txn, actor: actor, action: 'guardian_updated', entity: 'guardian', entityId: id);
    });
  }

  Future<void> delete(AuthContext actor, int id) async {
    actor.require(Perm.recordsDelete);
    final linked = await _db.db.query('student_guardians', where: 'guardian_id = ?', whereArgs: <Object?>[id], limit: 1);
    if (linked.isNotEmpty) throw const ConflictException('error.deleteBlocked', detail: 'guardian linked to students');
    await _db.transaction((txn) async {
      await txn.delete('guardians', where: 'id = ?', whereArgs: <Object?>[id]);
      await _audit.log(txn, actor: actor, action: 'guardian_deleted', entity: 'guardian', entityId: id);
    });
  }

  Future<List<PersonRef>> refs({String? search, int limit = 200}) async {
    final like = '%${(search ?? '').trim()}%';
    final rows = await _db.db.rawQuery(
      'SELECT id, full_name, phone FROM guardians WHERE full_name LIKE ? OR phone LIKE ? ORDER BY full_name LIMIT ?',
      <Object?>[like, like, limit],
    );
    return rows
        .map((r) => PersonRef(id: asInt(r['id']), label: asString(r['full_name']), sublabel: asStringOrNull(r['phone'])))
        .toList(growable: false);
  }
}
