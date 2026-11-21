import 'package:edora/features/examinations/domain/grading.dart';
import 'package:edora/features/results/domain/result_calculator.dart';
import 'package:edora/shared/models/examination.dart';
import 'package:flutter_test/flutter_test.dart';

SubjectMark _subject(int id, String name, double marks, {double full = 100, double pass = 33, bool absent = false}) {
  return SubjectMark(
    subjectId: id,
    subjectName: name,
    fullMark: full,
    passMark: pass,
    marks: marks,
    isAbsent: absent,
  );
}

void main() {
  group('GradingTable', () {
    final table = GradingTable.fallback();

    test('maps percentages to grades and GPA', () {
      expect(table.gradeFor(85), 'A+');
      expect(table.gpaFor(85), 5);
      expect(table.gradeFor(70), 'A');
      expect(table.gradeFor(59.5), 'B');
      expect(table.gradeFor(33), 'D');
      expect(table.gradeFor(32), 'F');
      expect(table.gradeFor(100), 'A+');
    });

    test('uses remarks from the configured scale', () {
      expect(table.remarkFor(85), 'Outstanding');
      expect(table.remarkFor(10), 'Fail');
    });

    test('reports the maximum GPA of the scale', () {
      expect(table.maxGpa, 5);
    });
  });

  group('subject pass rule', () {
    test('a subject passes at or above its own pass mark', () {
      expect(isSubjectPassed(marks: 33, isAbsent: false, passMark: 33), isTrue);
      expect(isSubjectPassed(marks: 32.9, isAbsent: false, passMark: 33), isFalse);
      expect(isSubjectPassed(marks: 90, isAbsent: true, passMark: 33), isFalse);
      expect(isSubjectPassed(marks: null, isAbsent: false, passMark: 33), isFalse);
    });
  });

  group('ResultCalculator.compute', () {
    final table = GradingTable.fallback();

    test('totals, percentage, GPA and grade for a passing student', () {
      final result = ResultCalculator.compute(
        studentId: 1,
        studentName: 'Ayesha',
        grading: table,
        subjects: <SubjectMark>[
          _subject(1, 'Bangla', 80),
          _subject(2, 'English', 70),
          _subject(3, 'Mathematics', 90),
        ],
      );
      expect(result.totalMarks, 240);
      expect(result.totalFull, 300);
      expect(result.percentage, 80);
      expect(result.failedSubjects, 0);
      expect(result.grade, 'A+');
      expect(result.gpa, closeTo(4.67, 0.01));
      expect(result.isPassed, isTrue);
    });

    test('a single failed subject caps the GPA and grade at F', () {
      final result = ResultCalculator.compute(
        studentId: 2,
        studentName: 'Rahim',
        grading: table,
        subjects: <SubjectMark>[
          _subject(1, 'Bangla', 80),
          _subject(2, 'English', 20),
        ],
      );
      expect(result.failedSubjects, 1);
      expect(result.gpa, 0);
      expect(result.grade, 'F');
      expect(result.isPassed, isFalse);
    });

    test('absent students score zero for that subject', () {
      final result = ResultCalculator.compute(
        studentId: 3,
        studentName: 'Karim',
        grading: table,
        subjects: <SubjectMark>[
          _subject(1, 'Bangla', 80),
          _subject(2, 'English', 0, absent: true),
        ],
      );
      expect(result.totalMarks, 80);
      expect(result.failedSubjects, 1);
    });

    test('an empty subject list produces a neutral result', () {
      final result = ResultCalculator.compute(
        studentId: 4,
        studentName: 'Empty',
        grading: table,
        subjects: const <SubjectMark>[],
      );
      expect(result.totalMarks, 0);
      expect(result.percentage, 0);
      expect(result.grade, '—');
      expect(result.gpa, 0);
    });
  });

  group('ranking and statistics', () {
    final table = GradingTable.fallback();
    final results = <StudentResult>[
      ResultCalculator.compute(
        studentId: 1,
        studentName: 'Ayesha',
        grading: table,
        subjects: <SubjectMark>[_subject(1, 'Bangla', 95)],
      ),
      ResultCalculator.compute(
        studentId: 2,
        studentName: 'Rahim',
        grading: table,
        subjects: <SubjectMark>[_subject(1, 'Bangla', 95)],
      ),
      ResultCalculator.compute(
        studentId: 3,
        studentName: 'Karim',
        grading: table,
        subjects: <SubjectMark>[_subject(1, 'Bangla', 40)],
      ),
    ];

    test('ties share the same position and the next rank skips', () {
      final ranked = ResultCalculator.rank(results);
      expect(ranked[0].position, 1);
      expect(ranked[1].position, 1);
      expect(ranked[2].position, 3);
    });

    test('pass rate and average percentage', () {
      expect(ResultCalculator.passRate(results), 100);
      expect(ResultCalculator.averagePercentage(results), closeTo(76.67, 0.01));
    });

    test('grade distribution is ordered by the grading scale', () {
      final distribution = ResultCalculator.gradeDistribution(results, table);
      expect(distribution.keys.first, 'A+');
      expect(distribution['A+'], 2);
      expect(distribution['C'], 1);
    });
  });
}
