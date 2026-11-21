import '../../../core/database/app_database.dart';
import '../../../core/utils/app_exceptions.dart';
import '../../../shared/models/examination.dart';
import '../../../shared/models/map_utils.dart';
import '../../../shared/models/people.dart';
import '../../examinations/domain/grading.dart';
import '../domain/result_calculator.dart';

/// Computes class results from stored marks. Nothing is cached: report cards and
/// merit lists always reflect the current grading configuration.
class ResultsRepository {
  ResultsRepository(this._db);

  final AppDatabase _db;

  Future<GradingTable> gradingTableFor(int? gradingSystemId) async {
    int? systemId = gradingSystemId;
    if (systemId == null) {
      final rows = await _db.db.query('grading_systems', where: 'is_default = 1', limit: 1);
      if (rows.isNotEmpty) systemId = asInt(rows.first['id']);
    }
    if (systemId == null) return GradingTable.fallback();
    final scales = await _db.db.query('grade_scales', where: 'system_id = ?', whereArgs: <Object?>[systemId], orderBy: 'min_percent DESC');
    if (scales.isEmpty) return GradingTable.fallback();
    return GradingTable(scales.map(GradeScale.fromMap).toList(growable: false));
  }

  /// Results for an exam, optionally limited to one section, ranked by GPA.
  Future<List<StudentResult>> forExam({required int examId, int? sectionId}) async {
    final examRows = await _db.db.query('examinations', where: 'id = ?', whereArgs: <Object?>[examId]);
    if (examRows.isEmpty) throw const NotFoundException();
    final exam = Examination.fromMap(examRows.first);
    final grading = await gradingTableFor(exam.gradingSystemId);

    final scheduleRows = await _db.db.rawQuery(
      '''
      SELECT s.subject_id, s.full_mark, s.pass_mark, sub.name AS subject_name
      FROM exam_schedules s JOIN subjects sub ON sub.id = s.subject_id
      WHERE s.exam_id = ? ORDER BY sub.name
      ''',
      <Object?>[examId],
    );
    if (scheduleRows.isEmpty) return const <StudentResult>[];

    final studentRows = await _db.db.rawQuery(
      '''
      SELECT s.*, e.roll_no, c.name AS class_name, sec.name AS section_name
      FROM students s
      JOIN enrollments e ON e.student_id = s.id AND e.session_id = ?
      LEFT JOIN classes c ON c.id = e.class_id
      LEFT JOIN sections sec ON sec.id = e.section_id
      WHERE s.status != 'archived' ${sectionId == null ? '' : 'AND e.section_id = ?'}
      ORDER BY e.roll_no IS NULL, e.roll_no, s.full_name
      ''',
      <Object?>[exam.sessionId, if (sectionId != null) sectionId],
    );
    if (studentRows.isEmpty) return const <StudentResult>[];

    final markRows = await _db.db.rawQuery(
      'SELECT student_id, subject_id, marks_obtained, is_absent, remarks FROM results WHERE exam_id = ?',
      <Object?>[examId],
    );
    final marksByStudent = <int, Map<int, Map<String, Object?>>>{};
    for (final row in markRows) {
      marksByStudent.putIfAbsent(asInt(row['student_id']), () => <int, Map<String, Object?>>{})[asInt(row['subject_id'])] = row;
    }

    final results = <StudentResult>[];
    for (final row in studentRows) {
      final student = Student.fromMap(row);
      final existing = marksByStudent[student.id];
      if (existing == null || existing.isEmpty) continue;
      final subjects = scheduleRows.map((schedule) {
        final mark = existing[asInt(schedule['subject_id'])];
        return SubjectMark(
          subjectId: asInt(schedule['subject_id']),
          subjectName: asString(schedule['subject_name']),
          fullMark: asDouble(schedule['full_mark'], 100),
          passMark: asDouble(schedule['pass_mark'], 33),
          marks: mark == null ? null : asDoubleOrNull(mark['marks_obtained']),
          isAbsent: mark == null ? false : asBool(mark['is_absent']),
          remarks: mark == null ? null : asStringOrNull(mark['remarks']),
        );
      }).toList(growable: false);

      results.add(ResultCalculator.compute(
        studentId: student.id,
        studentName: student.fullName,
        studentUid: student.studentUid,
        subjects: subjects,
        grading: grading,
        rollNo: asIntOrNull(row['roll_no']),
        className: asStringOrNull(row['class_name']),
        sectionName: asStringOrNull(row['section_name']),
      ));
    }
    return ResultCalculator.rank(results);
  }

  Future<StudentResult?> forStudent({required int examId, required int studentId}) async {
    final results = await forExam(examId: examId);
    for (final result in results) {
      if (result.studentId == studentId) return result;
    }
    return null;
  }

  Future<GradingTable> tableForExam(int examId) async {
    final rows = await _db.db.query('examinations', columns: <String>['grading_system_id'], where: 'id = ?', whereArgs: <Object?>[examId]);
    return gradingTableFor(rows.isEmpty ? null : asIntOrNull(rows.first['grading_system_id']));
  }

  /// Flat rows for the tabulation sheet / result report.
  Future<List<Map<String, Object?>>> tabulationRows({required int examId, int? sectionId}) async {
    final results = await forExam(examId: examId, sectionId: sectionId);
    return results
        .map((r) => <String, Object?>{
              'roll_no': r.rollNo,
              'student_uid': r.studentUid,
              'student_name': r.studentName,
              'class_name': r.className,
              'section_name': r.sectionName,
              'total_marks': r.totalMarks,
              'total_full': r.totalFull,
              'percentage': r.percentage,
              'gpa': r.gpa,
              'grade': r.grade,
              'position': r.position,
              'failed_subjects': r.failedSubjects,
            })
        .toList(growable: false);
  }
}
