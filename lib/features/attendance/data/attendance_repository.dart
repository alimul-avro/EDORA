
import '../../../core/database/app_database.dart';
import '../../../core/security/permissions.dart';
import '../../../core/services/audit_service.dart';
import '../../../core/utils/app_exceptions.dart';
import '../../../core/utils/folders.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/attendance.dart';
import '../../../shared/models/map_utils.dart';

class AttendanceRepository {
  AttendanceRepository(this._db, this._audit);

  final AppDatabase _db;
  final AuditService _audit;

  /// Roster for a section on [date], pre-filled with any existing marks.
  Future<List<AttendanceEntry>> studentSheet({
    required int sessionId,
    required int sectionId,
    required DateTime date,
  }) async {
    final iso = Formatters.isoDate(date);
    final rows = await _db.db.rawQuery(
      '''
      SELECT s.id AS student_id, s.full_name AS name, e.roll_no AS roll_no, a.status AS status, a.remarks AS remarks
      FROM enrollments e
      JOIN students s ON s.id = e.student_id
      LEFT JOIN student_attendance a ON a.student_id = s.id AND a.date = ?
      WHERE e.session_id = ? AND e.section_id = ? AND s.status != 'archived'
      ORDER BY e.roll_no IS NULL, e.roll_no, s.full_name COLLATE NOCASE
      ''',
      <Object?>[iso, sessionId, sectionId],
    );
    return rows
        .map((row) => AttendanceEntry(
              personId: asInt(row['student_id']),
              name: asString(row['name']),
              rollNo: asIntOrNull(row['roll_no']),
              status: asStringOrNull(row['status']),
              remarks: asStringOrNull(row['remarks']),
            ))
        .toList(growable: false);
  }

  /// Saving attendance. A repeat save for the same day is treated as a
  /// correction and therefore requires the `attendance.correct` permission.
  Future<int> saveStudentAttendance(
    AuthContext actor, {
    required DateTime date,
    required List<AttendanceEntry> entries,
    required bool allowCorrection,
  }) async {
    actor.require(Perm.attendanceMark);
    final marked = entries.where((e) => e.status != null).toList(growable: false);
    if (marked.isEmpty) throw const ValidationException(ValidationMsgs.required);
    final iso = Formatters.isoDate(date);
    final stamp = nowStamp();
    return _db.transaction((txn) async {
      final existing = await txn.rawQuery(
        'SELECT student_id FROM student_attendance WHERE date = ? AND student_id IN (${List<String>.filled(marked.length, '?').join(',')})',
        <Object?>[iso, ...marked.map((e) => e.personId)],
      );
      final existingIds = existing.map((r) => asInt(r['student_id'])).toSet();
      if (existingIds.isNotEmpty && !allowCorrection && !actor.can(Perm.attendanceCorrect)) {
        throw const ConflictException('attendance.duplicate');
      }
      var saved = 0;
      for (final entry in marked) {
        if (existingIds.contains(entry.personId)) {
          await txn.update(
            'student_attendance',
            <String, Object?>{
              'status': entry.status,
              'remarks': entry.remarks,
              'marked_by': actor.userIdOrNull,
              'updated_at': stamp,
            },
            where: 'student_id = ? AND date = ?',
            whereArgs: <Object?>[entry.personId, iso],
          );
        } else {
          await txn.insert('student_attendance', <String, Object?>{
            'student_id': entry.personId,
            'date': iso,
            'status': entry.status,
            'remarks': entry.remarks,
            'marked_by': actor.userIdOrNull,
            'created_at': stamp,
            'updated_at': stamp,
          });
        }
        saved++;
      }
      await _audit.log(
        txn,
        actor: actor,
        action: existingIds.isEmpty ? 'attendance_marked' : 'attendance_corrected',
        entity: 'student_attendance',
        entityId: iso,
        details: '$saved students',
      );
      return saved;
    });
  }

  Future<List<AttendanceEntry>> employeeSheet({required DateTime date}) async {
    final iso = Formatters.isoDate(date);
    final rows = await _db.db.rawQuery(
      '''
      SELECT e.id AS employee_id, e.full_name AS name, e.designation AS label, a.status, a.remarks
      FROM employees e
      LEFT JOIN employee_attendance a ON a.employee_id = e.id AND a.date = ?
      WHERE e.employment_status != 'terminated'
      ORDER BY e.type, e.full_name COLLATE NOCASE
      ''',
      <Object?>[iso],
    );
    return rows
        .map((row) => AttendanceEntry(
              personId: asInt(row['employee_id']),
              name: asString(row['name']),
              label: asStringOrNull(row['label']),
              status: asStringOrNull(row['status']),
              remarks: asStringOrNull(row['remarks']),
            ))
        .toList(growable: false);
  }

  Future<int> saveEmployeeAttendance(
    AuthContext actor, {
    required DateTime date,
    required List<AttendanceEntry> entries,
    required bool allowCorrection,
  }) async {
    actor.require(Perm.attendanceMark);
    final marked = entries.where((e) => e.status != null).toList(growable: false);
    if (marked.isEmpty) throw const ValidationException(ValidationMsgs.required);
    final iso = Formatters.isoDate(date);
    final stamp = nowStamp();
    return _db.transaction((txn) async {
      final existing = await txn.rawQuery(
        'SELECT employee_id FROM employee_attendance WHERE date = ? AND employee_id IN (${List<String>.filled(marked.length, '?').join(',')})',
        <Object?>[iso, ...marked.map((e) => e.personId)],
      );
      final existingIds = existing.map((r) => asInt(r['employee_id'])).toSet();
      if (existingIds.isNotEmpty && !allowCorrection && !actor.can(Perm.attendanceCorrect)) {
        throw const ConflictException('attendance.duplicate');
      }
      for (final entry in marked) {
        if (existingIds.contains(entry.personId)) {
          await txn.update(
            'employee_attendance',
            <String, Object?>{'status': entry.status, 'remarks': entry.remarks, 'marked_by': actor.userIdOrNull, 'updated_at': stamp},
            where: 'employee_id = ? AND date = ?',
            whereArgs: <Object?>[entry.personId, iso],
          );
        } else {
          await txn.insert('employee_attendance', <String, Object?>{
            'employee_id': entry.personId,
            'date': iso,
            'status': entry.status,
            'remarks': entry.remarks,
            'marked_by': actor.userIdOrNull,
            'created_at': stamp,
            'updated_at': stamp,
          });
        }
      }
      await _audit.log(txn, actor: actor, action: 'employee_attendance_marked', entity: 'employee_attendance', entityId: iso);
      return marked.length;
    });
  }

  /// Daily counts across the school (optionally a single section).
  Future<AttendanceDaySummary> daySummary(DateTime date, {int? sessionId, int? sectionId}) async {
    final iso = Formatters.isoDate(date);
    final args = <Object?>[iso];
    var join = '';
    if (sectionId != null) {
      join = 'JOIN enrollments e ON e.student_id = a.student_id AND e.section_id = ?';
      args.add(sectionId);
    }
    final rows = await _db.db.rawQuery(
      '''
      SELECT
        SUM(CASE WHEN a.status = 'present' THEN 1 ELSE 0 END) AS present,
        SUM(CASE WHEN a.status = 'absent' THEN 1 ELSE 0 END) AS absent,
        SUM(CASE WHEN a.status = 'late' THEN 1 ELSE 0 END) AS late,
        SUM(CASE WHEN a.status = 'leave' THEN 1 ELSE 0 END) AS leave_count
      FROM student_attendance a $join WHERE a.date = ?
      ''',
      args,
    );
    if (rows.isEmpty) {
      return AttendanceDaySummary(date: date, present: 0, absent: 0, late: 0, leave: 0);
    }
    final row = rows.first;
    return AttendanceDaySummary(
      date: date,
      present: asInt(row['present']),
      absent: asInt(row['absent']),
      late: asInt(row['late']),
      leave: asInt(row['leave_count']),
    );
  }

  /// Monthly per-student report for a section.
  Future<List<AttendanceMonthlyRow>> monthlyReport({
    required int sessionId,
    required int sectionId,
    required DateTime month,
  }) async {
    final start = DateTime(month.year, month.month, 1);
    final end = DateTime(month.year, month.month + 1, 0);
    final rows = await _db.db.rawQuery(
      '''
      SELECT s.id AS student_id, s.full_name AS student_name, e.roll_no,
        SUM(CASE WHEN a.status = 'present' THEN 1 ELSE 0 END) AS present,
        SUM(CASE WHEN a.status = 'absent' THEN 1 ELSE 0 END) AS absent,
        SUM(CASE WHEN a.status = 'late' THEN 1 ELSE 0 END) AS late,
        SUM(CASE WHEN a.status = 'leave' THEN 1 ELSE 0 END) AS leave_count
      FROM enrollments e
      JOIN students s ON s.id = e.student_id
      LEFT JOIN student_attendance a ON a.student_id = s.id AND a.date BETWEEN ? AND ?
      WHERE e.session_id = ? AND e.section_id = ? AND s.status != 'archived'
      GROUP BY s.id
      ORDER BY e.roll_no IS NULL, e.roll_no, s.full_name
      ''',
      <Object?>[Formatters.isoDate(start), Formatters.isoDate(end), sessionId, sectionId],
    );
    return rows
        .map((row) => AttendanceMonthlyRow(
              studentId: asInt(row['student_id']),
              name: asString(row['student_name']),
              present: asInt(row['present']),
              absent: asInt(row['absent']),
              late: asInt(row['late']),
              leave: asInt(row['leave_count']),
              rollNo: asIntOrNull(row['roll_no']),
            ))
        .toList(growable: false);
  }

  Future<AttendanceDaySummary> employeeDaySummary(DateTime date) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT
        SUM(CASE WHEN status = 'present' THEN 1 ELSE 0 END) AS present,
        SUM(CASE WHEN status = 'absent' THEN 1 ELSE 0 END) AS absent,
        SUM(CASE WHEN status = 'late' THEN 1 ELSE 0 END) AS late,
        SUM(CASE WHEN status = 'leave' THEN 1 ELSE 0 END) AS leave_count
      FROM employee_attendance WHERE date = ?
      ''',
      <Object?>[Formatters.isoDate(date)],
    );
    if (rows.isEmpty) return AttendanceDaySummary(date: date, present: 0, absent: 0, late: 0, leave: 0);
    final row = rows.first;
    return AttendanceDaySummary(
      date: date,
      present: asInt(row['present']),
      absent: asInt(row['absent']),
      late: asInt(row['late']),
      leave: asInt(row['leave_count']),
    );
  }

  /// History used by the attendance report and the student profile.
  Future<List<Map<String, Object?>>> studentHistory(int studentId, {int limit = 60}) async {
    return _db.db.rawQuery(
      'SELECT * FROM student_attendance WHERE student_id = ? ORDER BY date DESC LIMIT ?',
      <Object?>[studentId, limit],
    );
  }

  Future<List<Map<String, Object?>>> reportRows({
    required DateTime from,
    required DateTime to,
    int? sessionId,
  }) async {
    return _db.db.rawQuery(
      '''
      SELECT a.date, s.full_name AS student_name, s.student_uid, c.name AS class_name, sec.name AS section_name, a.status
      FROM student_attendance a
      JOIN students s ON s.id = a.student_id
      LEFT JOIN enrollments e ON e.student_id = s.id ${sessionId == null ? '' : 'AND e.session_id = ?'}
      LEFT JOIN classes c ON c.id = COALESCE(e.class_id, s.current_class_id)
      LEFT JOIN sections sec ON sec.id = COALESCE(e.section_id, s.current_section_id)
      WHERE a.date BETWEEN ? AND ?
      ORDER BY a.date DESC, s.full_name
      ''',
      <Object?>[if (sessionId != null) sessionId, Formatters.isoDate(from), Formatters.isoDate(to)],
    );
  }
}
