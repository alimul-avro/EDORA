import 'package:collection/collection.dart';
import 'package:sqflite_common/sqlite_api.dart';

import '../../../core/database/app_database.dart';
import '../../../core/security/permissions.dart';
import '../../../core/services/audit_service.dart';
import '../../../core/utils/app_exceptions.dart';
import '../../../core/utils/folders.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/examination.dart';
import '../../../shared/models/map_utils.dart';
import '../../../shared/models/people.dart';

class ExaminationsRepository {
  ExaminationsRepository(this._db, this._audit);

  final AppDatabase _db;
  final AuditService _audit;

  Future<List<Examination>> list({int? sessionId}) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT x.*, t.name AS exam_type_name, c.name AS class_name,
        (SELECT COUNT(*) FROM exam_schedules s WHERE s.exam_id = x.id) AS subject_count,
        (SELECT COUNT(*) FROM results r WHERE r.exam_id = x.id) AS result_count
      FROM examinations x
      LEFT JOIN exam_types t ON t.id = x.exam_type_id
      LEFT JOIN classes c ON c.id = x.class_id
      ${sessionId == null ? '' : 'WHERE x.session_id = ?'}
      ORDER BY x.start_date DESC, x.id DESC
      ''',
      sessionId == null ? null : <Object?>[sessionId],
    );
    return rows.map(Examination.fromMap).toList(growable: false);
  }

  Future<Examination?> byId(int id) async {
    final rows = await _db.db.query('examinations', where: 'id = ?', whereArgs: <Object?>[id]);
    return rows.isEmpty ? null : Examination.fromMap(rows.first);
  }

  Future<List<Examination>> upcoming({int limit = 5}) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT x.*, t.name AS exam_type_name, c.name AS class_name, 0 AS subject_count, 0 AS result_count
      FROM examinations x
      LEFT JOIN exam_types t ON t.id = x.exam_type_id
      LEFT JOIN classes c ON c.id = x.class_id
      WHERE x.status IN ('scheduled','ongoing') AND (x.start_date IS NULL OR x.start_date >= ?)
      ORDER BY x.start_date IS NULL, x.start_date LIMIT ?
      ''',
      <Object?>[nowDate(), limit],
    );
    return rows.map(Examination.fromMap).toList(growable: false);
  }

  Future<int> create(
    AuthContext actor, {
    required String name,
    required int sessionId,
    int? examTypeId,
    int? classId,
    DateTime? startDate,
    DateTime? endDate,
    int? gradingSystemId,
    String? instructions,
  }) async {
    actor.require(Perm.examsManage);
    if (name.trim().isEmpty) throw const ValidationException(ValidationMsgs.required);
    if (startDate != null && endDate != null && endDate.isBefore(startDate)) {
      throw const ValidationException(ValidationMsgs.dateOrder);
    }
    try {
      return await _db.transaction((txn) async {
        final id = await txn.insert('examinations', <String, Object?>{
          'name': name.trim(),
          'exam_type_id': examTypeId,
          'session_id': sessionId,
          'class_id': classId,
          'start_date': startDate == null ? null : Formatters.isoDate(startDate),
          'end_date': endDate == null ? null : Formatters.isoDate(endDate),
          'grading_system_id': gradingSystemId,
          'status': 'scheduled',
          'instructions': instructions,
          'created_at': nowStamp(),
        });
        await _audit.log(txn, actor: actor, action: 'exam_created', entity: 'examination', entityId: id, details: name);
        return id;
      });
    } on DatabaseException catch (error) {
      if ('$error'.contains('UNIQUE')) throw const ConflictException('validation.duplicate');
      rethrow;
    }
  }

  Future<void> setStatus(AuthContext actor, int examId, String status) async {
    actor.requireAny(<String>[Perm.examsManage, Perm.resultsPublish]);
    const allowed = <String>{'scheduled', 'ongoing', 'published', 'closed'};
    if (!allowed.contains(status)) throw const ValidationException(ValidationMsgs.range);
    await _db.transaction((txn) async {
      await txn.update('examinations', <String, Object?>{'status': status}, where: 'id = ?', whereArgs: <Object?>[examId]);
      await _audit.log(txn, actor: actor, action: 'exam_status', entity: 'examination', entityId: examId, details: status);
    });
  }

  Future<List<ExamScheduleEntry>> schedules(int examId) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT s.*, sub.name AS subject_name FROM exam_schedules s
      JOIN subjects sub ON sub.id = s.subject_id
      WHERE s.exam_id = ? ORDER BY s.exam_date, s.start_time, sub.name
      ''',
      <Object?>[examId],
    );
    return rows.map(ExamScheduleEntry.fromMap).toList(growable: false);
  }

  Future<int> addSchedule(
    AuthContext actor, {
    required int examId,
    required int subjectId,
    int? classId,
    DateTime? examDate,
    String? startTime,
    String? endTime,
    String? room,
    double fullMark = 100,
    double passMark = 33,
  }) async {
    actor.require(Perm.examsManage);
    if (passMark > fullMark) throw const ValidationException(ValidationMsgs.range);
    try {
      return await _db.transaction((txn) async {
        final id = await txn.insert('exam_schedules', <String, Object?>{
          'exam_id': examId,
          'class_id': classId,
          'subject_id': subjectId,
          'exam_date': examDate == null ? null : Formatters.isoDate(examDate),
          'start_time': startTime,
          'end_time': endTime,
          'room': room,
          'full_mark': fullMark,
          'pass_mark': passMark,
        });
        await _audit.log(txn, actor: actor, action: 'exam_schedule_added', entity: 'examination', entityId: examId);
        return id;
      });
    } on DatabaseException catch (error) {
      if ('$error'.contains('UNIQUE')) throw const ConflictException('validation.duplicate');
      rethrow;
    }
  }

  Future<void> removeSchedule(AuthContext actor, int scheduleId) async {
    actor.require(Perm.examsManage);
    await _db.transaction((txn) async {
      await txn.delete('exam_schedules', where: 'id = ?', whereArgs: <Object?>[scheduleId]);
      await _audit.log(txn, actor: actor, action: 'exam_schedule_removed', entity: 'exam_schedule', entityId: scheduleId);
    });
  }

  /// Builds the marks grid: scheduled subjects, enrolled students, existing marks.
  Future<MarksSheet> marksSheet({required int examId, int? sectionId}) async {
    final examRows = await _db.db.query('examinations', where: 'id = ?', whereArgs: <Object?>[examId]);
    if (examRows.isEmpty) throw const NotFoundException();
    final exam = Examination.fromMap(examRows.first);
    final scheduleRows = await _db.db.rawQuery(
      '''
      SELECT s.*, sub.name AS subject_name, sub.is_elective
      FROM exam_schedules s JOIN subjects sub ON sub.id = s.subject_id
      WHERE s.exam_id = ? ORDER BY sub.name
      ''',
      <Object?>[examId],
    );
    final subjects = scheduleRows
        .map((row) => SubjectMark(
              subjectId: asInt(row['subject_id']),
              subjectName: asString(row['subject_name']),
              fullMark: asDouble(row['full_mark'], 100),
              passMark: asDouble(row['pass_mark'], 33),
            ))
        .toList(growable: false);

    final studentRows = await _db.db.rawQuery(
      '''
      SELECT s.*, c.name AS class_name, sec.name AS section_name FROM students s
      JOIN enrollments e ON e.student_id = s.id AND e.session_id = ?
      LEFT JOIN classes c ON c.id = e.class_id
      LEFT JOIN sections sec ON sec.id = e.section_id
      WHERE s.status != 'archived' ${sectionId == null ? '' : 'AND e.section_id = ?'}
      ${exam.classId == null ? '' : 'AND (e.class_id = ? OR s.id IN (SELECT student_id FROM results WHERE exam_id = ?))'}
      GROUP BY s.id
      ORDER BY e.roll_no IS NULL, e.roll_no, s.full_name
      ''',
      <Object?>[exam.sessionId, if (sectionId != null) sectionId, if (exam.classId != null) ...<Object?>[exam.classId, examId]],
    );
    final students = studentRows.map(Student.fromMap).toList(growable: false);

    final resultRows = await _db.db.rawQuery('SELECT * FROM results WHERE exam_id = ?', <Object?>[examId]);
    final marks = <String, SubjectMark>{};
    for (final row in resultRows) {
      final key = '${asInt(row['student_id'])}:${asInt(row['subject_id'])}';
      final subject = subjects.where((s) => s.subjectId == asInt(row['subject_id'])).firstOrNull;
      if (subject == null) continue;
      marks[key] = subject.copyWith(
        marks: asDoubleOrNull(row['marks_obtained']),
        isAbsent: asBool(row['is_absent']),
        remarks: asStringOrNull(row['remarks']),
      );
    }
    return MarksSheet(exam: exam, subjects: subjects, students: students, marks: marks);
  }

  /// Upserts marks. Only subjects scheduled for the exam are accepted, and each
  /// mark is validated against its full mark.
  Future<int> saveMarks(
    AuthContext actor, {
    required int examId,
    required List<MarkEntry> entries,
  }) async {
    actor.require(Perm.examsMarks);
    final scheduleRows = await _db.db.query(
      'exam_schedules',
      columns: <String>['subject_id', 'full_mark'],
      where: 'exam_id = ?',
      whereArgs: <Object?>[examId],
    );
    final fullMarks = <int, double>{
      for (final row in scheduleRows) asInt(row['subject_id']): asDouble(row['full_mark'], 100),
    };
    final stamp = nowStamp();
    return _db.transaction((txn) async {
      var saved = 0;
      for (final entry in entries) {
        final fullMark = fullMarks[entry.subjectId];
        if (fullMark == null) {
          throw ValidationException(ValidationMsgs.range, detail: 'subject ${entry.subjectId} not scheduled');
        }
        if (!entry.isAbsent && (entry.marks == null || entry.marks! < 0 || entry.marks! > fullMark)) {
          throw ValidationException(ValidationMsgs.range, detail: 'marks outside 0..$fullMark');
        }
        await txn.insert(
          'results',
          <String, Object?>{
            'exam_id': examId,
            'student_id': entry.studentId,
            'subject_id': entry.subjectId,
            'marks_obtained': entry.isAbsent ? 0 : entry.marks,
            'is_absent': entry.isAbsent ? 1 : 0,
            'remarks': entry.remarks,
            'entered_by': actor.userIdOrNull,
            'created_at': stamp,
            'updated_at': stamp,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        saved++;
      }
      await _audit.log(txn, actor: actor, action: 'marks_saved', entity: 'examination', entityId: examId, details: '$saved marks');
      return saved;
    });
  }

  Future<List<Map<String, Object?>>> allMarks(int examId) async {
    return _db.db.rawQuery(
      '''
      SELECT r.*, sub.name AS subject_name, sub.full_mark, sub.pass_mark, s.full_name AS student_name
      FROM results r
      JOIN subjects sub ON sub.id = r.subject_id
      JOIN students s ON s.id = r.student_id
      WHERE r.exam_id = ? ORDER BY s.full_name, sub.name
      ''',
      <Object?>[examId],
    );
  }
}
