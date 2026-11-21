import 'package:sqflite_common/sqlite_api.dart';

import '../../../core/database/app_database.dart';
import '../../../core/security/permissions.dart';
import '../../../core/services/audit_service.dart';
import '../../../core/services/sequence_service.dart';
import '../../../core/utils/app_exceptions.dart';
import '../../../core/utils/folders.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/map_utils.dart';
import '../../../shared/models/people.dart';

/// Admission workflow: application → approval → confirmation, where confirmation
/// creates the student, guardian link and enrollment in one transaction.
class AdmissionsRepository {
  AdmissionsRepository(this._db, this._audit);

  final AppDatabase _db;
  final AuditService _audit;

  Future<List<AdmissionApplication>> list({String? status, String? search}) async {
    final clauses = <String>[];
    final args = <Object?>[];
    if (status != null && status.isNotEmpty && status != 'all') {
      clauses.add('a.status = ?');
      args.add(status);
    }
    if (search != null && search.trim().isNotEmpty) {
      clauses.add('(a.applicant_name LIKE ? OR a.application_no LIKE ? OR a.guardian_phone LIKE ?)');
      final like = '%${search.trim()}%';
      args.addAll(<Object?>[like, like, like]);
    }
    final rows = await _db.db.rawQuery(
      '''
      SELECT a.*, c.name AS class_name FROM admission_applications a
      LEFT JOIN classes c ON c.id = a.desired_class_id
      ${clauses.isEmpty ? '' : 'WHERE ${clauses.join(' AND ')}'}
      ORDER BY a.applied_on DESC, a.id DESC
      ''',
      args.isEmpty ? null : args,
    );
    return rows.map(AdmissionApplication.fromMap).toList(growable: false);
  }

  Future<AdmissionApplication?> byId(int id) async {
    final rows = await _db.db.query('admission_applications', where: 'id = ?', whereArgs: <Object?>[id]);
    return rows.isEmpty ? null : AdmissionApplication.fromMap(rows.first);
  }

  Future<int> create(
    AuthContext actor, {
    required String applicantName,
    String? gender,
    DateTime? dob,
    String? guardianName,
    String? guardianPhone,
    String? guardianEmail,
    String? address,
    String? previousSchool,
    int? desiredClassId,
    List<String> documents = const <String>[],
    DateTime? appliedOn,
  }) async {
    actor.require(Perm.admissionsManage);
    if (applicantName.trim().isEmpty) throw const ValidationException(ValidationMsgs.required);
    return _db.transaction((txn) async {
      final applicationNo = await SequenceService.next(txn, key: 'application', prefix: 'APP', width: 4);
      final id = await txn.insert('admission_applications', <String, Object?>{
        'application_no': applicationNo,
        'applicant_name': applicantName.trim(),
        'gender': gender,
        'dob': dob == null ? null : Formatters.isoDate(dob),
        'guardian_name': guardianName,
        'guardian_phone': guardianPhone,
        'guardian_email': guardianEmail,
        'address': address,
        'previous_school': previousSchool,
        'desired_class_id': desiredClassId,
        'documents': documents.join(','),
        'applied_on': Formatters.isoDate(appliedOn ?? DateTime.now()),
        'status': 'pending',
        'created_at': nowStamp(),
      });
      await _audit.log(txn, actor: actor, action: 'admission_applied', entity: 'admission', entityId: id, details: applicationNo);
      return id;
    });
  }

  Future<void> decide(
    AuthContext actor,
    int id, {
    required bool approve,
    String? note,
  }) async {
    actor.require(Perm.admissionsManage);
    await _db.transaction((txn) async {
      final rows = await txn.query('admission_applications', where: 'id = ?', whereArgs: <Object?>[id]);
      if (rows.isEmpty) throw const NotFoundException();
      if (asString(rows.first['status']) == 'confirmed') {
        throw const ConflictException('admissions.alreadyConfirmed');
      }
      await txn.update(
        'admission_applications',
        <String, Object?>{
          'status': approve ? 'approved' : 'rejected',
          'decision_note': note,
          'decided_on': nowDate(),
          'decided_by': actor.userIdOrNull,
        },
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
      await _audit.log(
        txn,
        actor: actor,
        action: approve ? 'admission_approved' : 'admission_rejected',
        entity: 'admission',
        entityId: id,
        details: note,
      );
    });
  }

  /// Confirms an approved application and creates the student record.
  Future<int> confirm(
    AuthContext actor, {
    required int applicationId,
    required int classId,
    int? sectionId,
    int? sessionId,
    DateTime? admissionDate,
  }) async {
    actor.requireAny(<String>[Perm.admissionsManage, Perm.studentsManage]);
    return _db.transaction((txn) async {
      final rows = await txn.query('admission_applications', where: 'id = ?', whereArgs: <Object?>[applicationId]);
      if (rows.isEmpty) throw const NotFoundException();
      final application = rows.first;
      if (asString(application['status']) == 'confirmed') {
        throw const ConflictException('admissions.alreadyConfirmed');
      }
      final resolvedSession = sessionId ?? await _currentSessionId(txn);
      final stamp = nowStamp();

      final admissionNo = await SequenceService.next(txn, key: 'admission', prefix: 'ADM', width: 4);
      final studentUid = await SequenceService.next(txn, key: 'student', prefix: 'EDU', width: 4);

      final studentId = await txn.insert('students', <String, Object?>{
        'student_uid': studentUid,
        'admission_no': admissionNo,
        'full_name': asString(application['applicant_name']),
        'gender': asStringOrNull(application['gender']),
        'dob': asStringOrNull(application['dob']),
        'phone': asStringOrNull(application['guardian_phone']),
        'email': asStringOrNull(application['guardian_email']),
        'address': asStringOrNull(application['address']),
        'admission_date': Formatters.isoDate(admissionDate ?? DateTime.now()),
        'status': 'active',
        'current_class_id': classId,
        'current_section_id': sectionId,
        'previous_school': asStringOrNull(application['previous_school']),
        'created_at': stamp,
        'updated_at': stamp,
      });

      final guardianName = asStringOrNull(application['guardian_name']);
      if (guardianName != null) {
        final guardianId = await txn.insert('guardians', <String, Object?>{
          'full_name': guardianName,
          'relation': 'Guardian',
          'phone': asStringOrNull(application['guardian_phone']),
          'email': asStringOrNull(application['guardian_email']),
          'address': asStringOrNull(application['address']),
          'is_emergency': 1,
          'created_at': stamp,
        });
        await txn.insert('student_guardians', <String, Object?>{
          'student_id': studentId,
          'guardian_id': guardianId,
          'relationship': 'Guardian',
          'is_primary': 1,
        });
      }

      if (resolvedSession != null) {
        final roll = await txn.rawQuery(
          'SELECT COALESCE(MAX(roll_no), 0) + 1 AS next FROM enrollments WHERE session_id = ? AND section_id IS ?',
          <Object?>[resolvedSession, sectionId],
        );
        await txn.insert('enrollments', <String, Object?>{
          'student_id': studentId,
          'session_id': resolvedSession,
          'class_id': classId,
          'section_id': sectionId,
          'roll_no': asInt(roll.first['next'], 1),
          'status': 'enrolled',
          'enrolled_on': nowDate(),
        });
      }

      await txn.update(
        'admission_applications',
        <String, Object?>{
          'status': 'confirmed',
          'student_id': studentId,
          'decided_on': nowDate(),
          'decided_by': actor.userIdOrNull,
        },
        where: 'id = ?',
        whereArgs: <Object?>[applicationId],
      );

      await _audit.log(
        txn,
        actor: actor,
        action: 'admission_confirmed',
        entity: 'admission',
        entityId: applicationId,
        details: admissionNo,
      );
      return studentId;
    });
  }

  Future<int?> _currentSessionId(DatabaseExecutor executor) async {
    final rows = await executor.query('academic_sessions', columns: <String>['id'], where: 'is_current = 1', limit: 1);
    return rows.isEmpty ? null : asInt(rows.first['id']);
  }
}
