import 'dart:math' as math;

import '../../../shared/models/examination.dart';

/// Grade lookup driven entirely by the school's configured `grade_scales`, so
/// no grading system is hard-coded into the application.
class GradingTable {
  const GradingTable(this.scales);

  final List<GradeScale> scales;

  bool get isEmpty => scales.isEmpty;

  double get maxGpa => scales.isEmpty ? 0 : scales.map((s) => s.gpa).reduce(math.max);

  GradeScale? scaleForPercent(double percent) {
    final clamped = percent.clamp(0, 100).toDouble();
    for (final scale in scales) {
      if (clamped >= scale.minPercent && clamped <= scale.maxPercent + 0.0001) {
        return scale;
      }
    }
    // Fall back to the nearest lower band so a 100.5% rounding never yields '-'.
    GradeScale? best;
    for (final scale in scales) {
      if (clamped >= scale.minPercent && (best == null || scale.minPercent > best.minPercent)) {
        best = scale;
      }
    }
    return best;
  }

  String gradeFor(double percent) => scaleForPercent(percent)?.grade ?? '—';

  double gpaFor(double percent) => scaleForPercent(percent)?.gpa ?? 0;

  String remarkFor(double percent) => scaleForPercent(percent)?.remarks ?? '';

  /// Percentage scale used when a school has no grading system configured yet.
  static GradingTable fallback() => const GradingTable(<GradeScale>[
        GradeScale(id: 0, grade: 'A+', minPercent: 80, maxPercent: 100, gpa: 5, remarks: 'Outstanding'),
        GradeScale(id: 0, grade: 'A', minPercent: 70, maxPercent: 79.99, gpa: 4, remarks: 'Excellent'),
        GradeScale(id: 0, grade: 'A-', minPercent: 60, maxPercent: 69.99, gpa: 3.5, remarks: 'Very good'),
        GradeScale(id: 0, grade: 'B', minPercent: 50, maxPercent: 59.99, gpa: 3, remarks: 'Good'),
        GradeScale(id: 0, grade: 'C', minPercent: 40, maxPercent: 49.99, gpa: 2, remarks: 'Satisfactory'),
        GradeScale(id: 0, grade: 'D', minPercent: 33, maxPercent: 39.99, gpa: 1, remarks: 'Pass'),
        GradeScale(id: 0, grade: 'F', minPercent: 0, maxPercent: 32.99, gpa: 0, remarks: 'Fail'),
      ]);

  factory GradingTable.fromSystem(GradingSystem? system) {
    if (system == null || system.scales.isEmpty) return fallback();
    final sorted = <GradeScale>[...system.scales]..sort((a, b) => b.minPercent.compareTo(a.minPercent));
    return GradingTable(sorted);
  }
}

/// Configurable pass rule: a subject is passed when the mark reaches the pass
/// mark stored on the subject/exam schedule (never a magic constant).
bool isSubjectPassed({required double? marks, required bool isAbsent, required double passMark}) {
  if (isAbsent || marks == null) return false;
  return marks >= passMark;
}
