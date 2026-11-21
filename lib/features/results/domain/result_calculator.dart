import 'dart:math' as math;

import '../../../shared/models/examination.dart';
import '../../../shared/models/map_utils.dart';
import '../../examinations/domain/grading.dart';

/// Pure result maths: totals, percentage, GPA, grade, pass/fail and ranking.
/// Kept free of database access so it can be unit tested exhaustively.
abstract final class ResultCalculator {
  static StudentResult compute({
    required int studentId,
    required String studentName,
    required List<SubjectMark> subjects,
    required GradingTable grading,
    int? rollNo,
    String? className,
    String? sectionName,
    String? studentUid,
  }) {
    final totalFull = subjects.fold<double>(0, (sum, m) => sum + m.fullMark);
    final totalMarks = subjects.fold<double>(
      0,
      (sum, m) => sum + (m.isAbsent ? 0 : (m.marks ?? 0)),
    );
    final percentage = totalFull == 0 ? 0.0 : (totalMarks / totalFull) * 100;

    var failedSubjects = 0;
    var gpaSum = 0.0;
    final graded = <SubjectMark>[];
    for (final subject in subjects) {
      final scored = subject.isAbsent ? 0.0 : (subject.marks ?? 0);
      final subjectPercent = subject.fullMark == 0 ? 0.0 : (scored / subject.fullMark) * 100;
      final grade = grading.gradeFor(subjectPercent);
      final gpa = grading.gpaFor(subjectPercent);
      final passed = isSubjectPassed(
        marks: scored,
        isAbsent: subject.isAbsent,
        passMark: subject.passMark,
      );
      if (!passed) failedSubjects++;
      gpaSum += gpa;
      graded.add(subject.copyWith(grade: grade, gpa: gpa));
    }

    final gpa = subjects.isEmpty ? 0.0 : gpaSum / subjects.length;
    // A failure in any subject caps the overall GPA, matching Bangladeshi
    // practice while remaining driven by the configured scale (grade 'F' => 0).
    final effectiveGpa = failedSubjects > 0 ? 0.0 : gpa;
    final grade = subjects.isEmpty
        ? '—'
        : (failedSubjects > 0 ? 'F' : grading.gradeFor(percentage));

    return StudentResult(
      studentId: studentId,
      studentName: studentName,
      subjects: graded,
      totalMarks: roundMoney(totalMarks),
      totalFull: roundMoney(totalFull),
      percentage: roundMoney(percentage),
      gpa: (effectiveGpa * 100).roundToDouble() / 100,
      grade: grade,
      failedSubjects: failedSubjects,
      rollNo: rollNo,
      className: className,
      sectionName: sectionName,
      remarks: subjects.isEmpty ? null : grading.remarkFor(percentage),
      studentUid: studentUid,
    );
  }

  /// Ranks results by GPA, then total marks, then name. Ties share a position.
  static List<StudentResult> rank(List<StudentResult> results) {
    final sorted = <StudentResult>[...results]..sort((a, b) {
        final byGpa = b.gpa.compareTo(a.gpa);
        if (byGpa != 0) return byGpa;
        final byMarks = b.totalMarks.compareTo(a.totalMarks);
        if (byMarks != 0) return byMarks;
        return a.studentName.toLowerCase().compareTo(b.studentName.toLowerCase());
      });
    final ranked = <StudentResult>[];
    var lastRank = 1;
    for (var i = 0; i < sorted.length; i++) {
      final current = sorted[i];
      if (i > 0) {
        final previous = sorted[i - 1];
        final tied = previous.gpa == current.gpa && previous.totalMarks == current.totalMarks;
        if (!tied) lastRank = i + 1;
      }
      ranked.add(current.copyWith(position: lastRank));
    }
    return ranked;
  }

  /// Class averages used by the performance report.
  static double averagePercentage(List<StudentResult> results) {
    if (results.isEmpty) return 0;
    final total = results.fold<double>(0, (sum, r) => sum + r.percentage);
    return roundMoney(total / results.length);
  }

  static double passRate(List<StudentResult> results) {
    if (results.isEmpty) return 0;
    final passed = results.where((r) => r.isPassed).length;
    return roundMoney(passed / results.length * 100);
  }

  /// Grade distribution for charts: grade -> count, ordered by GPA desc.
  static Map<String, int> gradeDistribution(List<StudentResult> results, GradingTable grading) {
    final counts = <String, int>{};
    for (final result in results) {
      counts.update(result.grade, (value) => value + 1, ifAbsent: () => 1);
    }
    final grades = grading.scales.map((s) => s.grade).toList();
    final ordered = <String, int>{};
    for (final grade in grades) {
      if (counts.containsKey(grade)) ordered[grade] = counts[grade]!;
    }
    for (final entry in counts.entries) {
      ordered.putIfAbsent(entry.key, () => entry.value);
    }
    return ordered;
  }

  /// Highest GPA achievable, used to scale the GPA column in prints.
  static double maxGpa(GradingTable grading) => math.max(5.0, grading.maxGpa);
}
