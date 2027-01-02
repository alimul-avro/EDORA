import 'dart:convert';

import 'package:csv/csv.dart';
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

/// Field bundle for creating/updating a student.
class StudentDraft {
  const StudentDraft({
    required this.fullName,
    this.fullNameBn,
    this.gender,
    this.dob,
    this.bloodGroup,
    this.religion,
    this.phone,
    this.email,
    this.address,
    this.photoPath,
    this.admissionDate,
    this.previousSchool,
    this.status = 'active',
    this.classId,
    this.sectionId,
    this.sessionId,
    this.rollNo,
    this.guardian,
  });

  final String fullName;
  final String? fullNameBn;
  final String? gender;
  final DateTime? dob;
  final String? bloodGroup;
  final String? religion;
  final String? phone;
  final String? email;
  final String? address;
  final String? photoPath;
  final DateTime? admissionDate;
  final String? previousSchool;
  final String status;
  final int? classId;
  final int? sectionId;
  final int? sessionId;
  final int? rollNo;
  final GuardianDraft? guardian;
}

class GuardianDraft {
  const GuardianDraft({
    required this.fullName,
    this.relation,
    this.phone,
    this.email,
    this.occupation,
    this.address,
  });

  final String fullName;
  final String? relation;
  final String? phone;
  final String? email;
  final String? occupation;
  final String? address;
}

class ImportOutcome {
  const ImportOutcome({required this.imported, required this.skipped, required this.errors});

  final int imported;
  final int skipped;
  final List<String> errors;
}

class StudentsRepository {
  StudentsRepository(this._db, this._audit);

  final AppDatabase _db;
  final AuditService _audit;

  (String, List<Object?>) _where({String? query, String? status, int? classId, int? sectionId}) {
    final clauses = <String>[];
    final args = <Object?>[];
    if (query != null && query.trim().isNotEmpty) {
      clauses.add('(s.full_name LIKE ? OR s.full_name_bn LIKE ? OR s.student_uid LIKE ? OR s.admission_no LIKE ? OR s.phone LIKE ?)');
      final like = '%${query.trim()}%';
      args.addAll(<Object?>[like, like, like, like, like]);
    }
    if (status != null && status.isNotEmpty && status != 'all') {
      clauses.add('s.status = ?');
      args.add(status);
    }
    if (classId != null) {
      clauses.add('s.current_class_id = ?');
      args.add(classId);
    }
    if (sectionId != null) {
      clauses.add('s.current_section_id = ?');
      args.add(sectionId);
    }
    return (clauses.isEmpty ? '' : 'WHERE ${clauses.join(' AND ')}', args);
  }

  /// How many students [list] would give without its limit.
  Future<int> countOf({String? query, String? status, int? classId, int? sectionId}) {
    final (where, args) = _where(query: query, status: status, classId: classId, sectionId: sectionId);
    return _db.count('SELECT COUNT(*) FROM students s $where', args);
  }

  /// All students by default: a list or an export must not stop halfway without a word.
  Future<List<Student>> list({String? query, String? status, int? classId, int? sectionId, int limit = -1}) async {
    final (where, args) = _where(query: query, status: status, classId: classId, sectionId: sectionId);
    final rows = await _db.db.rawQuery(
      '''
      SELECT s.*, c.name AS class_name, sec.name AS section_name
      FROM students s
      LEFT JOIN classes c ON c.id = s.current_class_id
      LEFT JOIN sections sec ON sec.id = s.current_section_id
      $where
      ORDER BY s.status = 'active' DESC, s.full_name COLLATE NOCASE
      LIMIT ?
      ''',
      <Object?>[...args, limit],
    );
    return rows.map(Student.fromMap).toList(growable: false);
  }

  Future<Student?> byId(int id) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT s.*, c.name AS class_name, sec.name AS section_name
      FROM students s
      LEFT JOIN classes c ON c.id = s.current_class_id
      LEFT JOIN sections sec ON sec.id = s.current_section_id
      WHERE s.id = ?
      ''',
      <Object?>[id],
    );
    if (rows.isEmpty) return null;
    return Student.fromMap(rows.first);
  }

  Future<List<Student>> recentAdmissions({int limit = 6}) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT s.*, c.name AS class_name, sec.name AS section_name
      FROM students s
      LEFT JOIN classes c ON c.id = s.current_class_id
      LEFT JOIN sections sec ON sec.id = s.current_section_id
      ORDER BY s.admission_date DESC, s.id DESC LIMIT ?
      ''',
      <Object?>[limit],
    );
    return rows.map(Student.fromMap).toList(growable: false);
  }

  Future<int> create(AuthContext actor, StudentDraft draft) async {
    actor.require(Perm.studentsManage);
    if (draft.fullName.trim().isEmpty) throw const ValidationException(ValidationMsgs.required);
    final stamp = nowStamp();
    try {
      return await _db.transaction((txn) async {
        final admissionNo = await SequenceService.next(txn, key: 'admission', prefix: 'ADM', width: 4);
        final studentUid = await SequenceService.next(txn, key: 'student', prefix: 'EDU', width: 4);
        final now = DateTime.now();
        final id = await txn.insert('students', <String, Object?>{
          'student_uid': studentUid,
          'admission_no': admissionNo,
          'full_name': draft.fullName.trim(),
          'full_name_bn': draft.fullNameBn?.trim(),
          'gender': draft.gender,
          'dob': draft.dob == null ? null : Formatters.isoDate(draft.dob!),
          'blood_group': draft.bloodGroup,
          'religion': draft.religion,
          'phone': draft.phone,
          'email': draft.email,
          'address': draft.address,
          'photo_path': draft.photoPath,
          'admission_date': Formatters.isoDate(draft.admissionDate ?? now),
          'status': draft.status,
          'current_class_id': draft.classId,
          'current_section_id': draft.sectionId,
          'previous_school': draft.previousSchool,
          'created_at': stamp,
          'updated_at': stamp,
        });

        if (draft.classId != null) {
          final sessionId = draft.sessionId ?? await _currentSessionId(txn);
          if (sessionId != null) {
            final roll = await txn.rawQuery(
              'SELECT COALESCE(MAX(roll_no), 0) + 1 AS next FROM enrollments WHERE session_id = ? AND section_id IS ?',
              <Object?>[sessionId, draft.sectionId],
            );
            await txn.insert('enrollments', <String, Object?>{
              'student_id': id,
              'session_id': sessionId,
              'class_id': draft.classId,
              'section_id': draft.sectionId,
              'roll_no': draft.rollNo ?? asInt(roll.first['next'], 1),
              'status': 'enrolled',
              'enrolled_on': nowDate(),
            });
          }
        }

        final guardian = draft.guardian;
        if (guardian != null && guardian.fullName.trim().isNotEmpty) {
          final guardianId = await _upsertGuardian(txn, guardian);
          await txn.insert(
            'student_guardians',
            <String, Object?>{
              'student_id': id,
              'guardian_id': guardianId,
              'relationship': guardian.relation ?? 'Guardian',
              'is_primary': 1,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }

        await _audit.log(txn, actor: actor, action: 'student_created', entity: 'student', entityId: id, details: admissionNo);
        return id;
      });
    } on DatabaseException catch (error) {
      if ('$error'.contains('UNIQUE')) throw const ConflictException('validation.duplicate');
      rethrow;
    }
  }

  Future<void> update(AuthContext actor, int id, StudentDraft draft) async {
    actor.require(Perm.studentsManage);
    await _db.transaction((txn) async {
      await txn.update(
        'students',
        <String, Object?>{
          'full_name': draft.fullName.trim(),
          'full_name_bn': draft.fullNameBn?.trim(),
          'gender': draft.gender,
          'dob': draft.dob == null ? null : Formatters.isoDate(draft.dob!),
          'blood_group': draft.bloodGroup,
          'religion': draft.religion,
          'phone': draft.phone,
          'email': draft.email,
          'address': draft.address,
          'photo_path': draft.photoPath,
          'previous_school': draft.previousSchool,
          'status': draft.status,
          'current_class_id': draft.classId,
          'current_section_id': draft.sectionId,
          'updated_at': nowStamp(),
        },
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
      await _audit.log(txn, actor: actor, action: 'student_updated', entity: 'student', entityId: id);
    });
  }

  /// Archiving is the only "delete": financial and academic history must stay.
  Future<void> archive(AuthContext actor, int id) async {
    actor.require(Perm.studentsManage);
    await _db.transaction((txn) async {
      await txn.update(
        'students',
        <String, Object?>{'status': 'archived', 'updated_at': nowStamp()},
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
      await txn.update(
        'enrollments',
        <String, Object?>{'status': 'completed', 'completed_on': nowDate()},
        where: 'student_id = ? AND status = ?',
        whereArgs: <Object?>[id, 'enrolled'],
      );
      await _audit.log(txn, actor: actor, action: 'student_archived', entity: 'student', entityId: id);
    });
  }

  Future<void> setStatus(AuthContext actor, int id, String status) async {
    actor.require(Perm.studentsManage);
    const allowed = <String>{'active', 'inactive', 'transferred', 'graduated'};
    if (!allowed.contains(status)) throw const ValidationException(ValidationMsgs.range);
    await _db.transaction((txn) async {
      await txn.update(
        'students',
        <String, Object?>{'status': status, 'updated_at': nowStamp()},
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
      await _audit.log(txn, actor: actor, action: 'student_status', entity: 'student', entityId: id, details: status);
    });
  }

  Future<int?> _currentSessionId(DatabaseExecutor executor) async {
    final rows = await executor.query('academic_sessions', columns: <String>['id'], where: 'is_current = 1', limit: 1);
    return rows.isEmpty ? null : asInt(rows.first['id']);
  }

  Future<int> _upsertGuardian(Transaction txn, GuardianDraft draft) async {
    final phone = draft.phone?.trim();
    if (phone != null && phone.isNotEmpty) {
      final existing = await txn.query('guardians', columns: <String>['id'], where: 'phone = ?', whereArgs: <Object?>[phone]);
      if (existing.isNotEmpty) {
        final id = asInt(existing.first['id']);
        await txn.update(
          'guardians',
          <String, Object?>{'full_name': draft.fullName.trim(), 'relation': draft.relation, 'occupation': draft.occupation},
          where: 'id = ?',
          whereArgs: <Object?>[id],
        );
        return id;
      }
    }
    return txn.insert('guardians', <String, Object?>{
      'full_name': draft.fullName.trim(),
      'relation': draft.relation,
      'phone': phone,
      'email': draft.email,
      'occupation': draft.occupation,
      'address': draft.address,
      'is_emergency': 0,
      'created_at': nowStamp(),
    });
  }

  Future<List<Guardian>> guardiansOf(int studentId) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT g.*, sg.relationship FROM student_guardians sg
      JOIN guardians g ON g.id = sg.guardian_id
      WHERE sg.student_id = ? ORDER BY sg.is_primary DESC, g.full_name
      ''',
      <Object?>[studentId],
    );
    return rows.map(Guardian.fromMap).toList(growable: false);
  }

  Future<void> linkGuardian(
    AuthContext actor, {
    required int studentId,
    required int guardianId,
    required String relationship,
    bool isPrimary = false,
  }) async {
    actor.require(Perm.guardiansManage);
    await _db.transaction((txn) async {
      if (isPrimary) {
        await txn.update('student_guardians', <String, Object?>{'is_primary': 0}, where: 'student_id = ?', whereArgs: <Object?>[studentId]);
      }
      await txn.insert(
        'student_guardians',
        <String, Object?>{
          'student_id': studentId,
          'guardian_id': guardianId,
          'relationship': relationship,
          'is_primary': isPrimary ? 1 : 0,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await _audit.log(txn, actor: actor, action: 'guardian_linked', entity: 'student', entityId: studentId, details: '$guardianId');
    });
  }

  Future<void> unlinkGuardian(AuthContext actor, {required int studentId, required int guardianId}) async {
    actor.require(Perm.guardiansManage);
    await _db.transaction((txn) async {
      await txn.delete(
        'student_guardians',
        where: 'student_id = ? AND guardian_id = ?',
        whereArgs: <Object?>[studentId, guardianId],
      );
      await _audit.log(txn, actor: actor, action: 'guardian_unlinked', entity: 'student', entityId: studentId);
    });
  }

  Future<List<Map<String, Object?>>> academicHistory(int studentId) async {
    return _db.db.rawQuery(
      '''
      SELECT e.*, ses.name AS session_name, c.name AS class_name, sec.name AS section_name
      FROM enrollments e
      JOIN academic_sessions ses ON ses.id = e.session_id
      JOIN classes c ON c.id = e.class_id
      LEFT JOIN sections sec ON sec.id = e.section_id
      WHERE e.student_id = ?
      ORDER BY ses.start_date DESC
      ''',
      <Object?>[studentId],
    );
  }

  /// CSV import. Columns: full_name, full_name_bn, gender, dob, phone, address,
  /// guardian_name, guardian_phone, class, section. Rows are validated
  /// individually so one bad line does not reject the whole file.
  Future<ImportOutcome> importCsv(
    AuthContext actor, {
    required String content,
    int? sessionId,
    int? classId,
    int? sectionId,
  }) async {
    actor.require(Perm.studentsManage);
    final rows = const CsvToListConverter(shouldParseNumbers: false, eol: '\n').convert(content.replaceAll('\r\n', '\n'));
    if (rows.isEmpty) return const ImportOutcome(imported: 0, skipped: 0, errors: <String>['empty file']);
    final header = rows.first.map((e) => '$e'.trim().toLowerCase()).toList();
    int indexOf(String name) => header.indexOf(name);
    final nameIdx = indexOf('full_name');
    if (nameIdx == -1) {
      return const ImportOutcome(imported: 0, skipped: 0, errors: <String>['missing full_name column']);
    }
    var imported = 0;
    var skipped = 0;
    final errors = <String>[];
    for (var i = 1; i < rows.length; i++) {
      final row = rows[i];
      if (row.isEmpty) continue;
      String? cell(String column) {
        final idx = indexOf(column);
        if (idx == -1 || idx >= row.length) return null;
        final value = '${row[idx]}'.trim();
        return value.isEmpty ? null : value;
      }

      final name = cell('full_name');
      if (name == null) {
        skipped++;
        errors.add('row ${i + 1}: missing name');
        continue;
      }
      final guardianName = cell('guardian_name');
      try {
        await create(
          actor,
          StudentDraft(
            fullName: name,
            fullNameBn: cell('full_name_bn'),
            gender: _normaliseGender(cell('gender')),
            dob: Formatters.tryParseDate(cell('dob')),
            phone: cell('phone'),
            address: cell('address'),
            classId: classId,
            sectionId: sectionId,
            sessionId: sessionId,
            guardian: guardianName == null
                ? null
                : GuardianDraft(
                    fullName: guardianName,
                    relation: cell('guardian_relation') ?? 'Guardian',
                    phone: cell('guardian_phone'),
                  ),
          ),
        );
        imported++;
      } on Object catch (error) {
        skipped++;
        errors.add('row ${i + 1}: $error');
      }
    }
    await _audit.log(_db.db, actor: actor, action: 'students_imported', entity: 'student', details: '$imported rows');
    return ImportOutcome(imported: imported, skipped: skipped, errors: errors);
  }

  String? _normaliseGender(String? raw) {
    final value = raw?.toLowerCase();
    if (value == null) return null;
    if (value.startsWith('m') || value.startsWith('ছেলে') || value == 'male') return 'male';
    if (value.startsWith('f') || value.startsWith('মেয়ে') || value == 'female') return 'female';
    return 'other';
  }

  /// Printable profile payload (student + guardians + history + dues).
  Future<Map<String, Object?>> profilePayload(int studentId) async {
    final student = await byId(studentId);
    if (student == null) throw const NotFoundException();
    final guardians = await guardiansOf(studentId);
    final history = await academicHistory(studentId);
    final dues = await _db.db.rawQuery(
      'SELECT COALESCE(SUM(amount - discount + fine - paid_amount), 0) AS balance FROM fee_invoices WHERE student_id = ? AND status != ?',
      <Object?>[studentId, 'cancelled'],
    );
    return <String, Object?>{
      'student': student,
      'guardians': guardians,
      'history': history,
      'balance': dues.isEmpty ? 0 : asDouble(dues.first['balance']),
    };
  }

  /// JSON snapshot used by the import/export centre.
  String toCsv(List<Student> students) {
    final rows = <List<Object?>>[
      <Object?>['student_uid', 'admission_no', 'full_name', 'gender', 'class', 'section', 'phone', 'status'],
      for (final student in students)
        <Object?>[
          student.studentUid,
          student.admissionNo,
          student.fullName,
          student.gender ?? '',
          student.className ?? '',
          student.sectionName ?? '',
          student.phone ?? '',
          student.status,
        ],
    ];
    return const ListToCsvConverter().convert(rows);
  }

  /// Exports a full JSON dump of one student (used by the backup attachments).
  String toJson(Student student) => jsonEncode(<String, Object?>{
        'student_uid': student.studentUid,
        'admission_no': student.admissionNo,
        'full_name': student.fullName,
        'status': student.status,
      });
}
