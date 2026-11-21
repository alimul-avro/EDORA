import 'package:flutter/foundation.dart';

import 'map_utils.dart';
import 'people.dart';

@immutable
class ExamType {
  const ExamType({required this.id, required this.name, this.weight = 100});

  final int id;
  final String name;
  final double weight;

  factory ExamType.fromMap(Map<String, Object?> map) => ExamType(
        id: asInt(map['id']),
        name: asString(map['name']),
        weight: asDouble(map['weight'], 100),
      );
}

@immutable
class Examination {
  const Examination({
    required this.id,
    required this.name,
    required this.sessionId,
    required this.status,
    this.examTypeId,
    this.examTypeName,
    this.classId,
    this.className,
    this.startDate,
    this.endDate,
    this.gradingSystemId,
    this.instructions,
    this.subjectCount = 0,
    this.resultCount = 0,
  });

  final int id;
  final String name;
  final int sessionId;
  final String status;
  final int? examTypeId;
  final String? examTypeName;
  final int? classId;
  final String? className;
  final DateTime? startDate;
  final DateTime? endDate;
  final int? gradingSystemId;
  final String? instructions;
  final int subjectCount;
  final int resultCount;

  bool get isPublished => status == 'published' || status == 'closed';

  factory Examination.fromMap(Map<String, Object?> map) => Examination(
        id: asInt(map['id']),
        name: asString(map['name']),
        sessionId: asInt(map['session_id']),
        status: asString(map['status'], 'scheduled'),
        examTypeId: asIntOrNull(map['exam_type_id']),
        examTypeName: asStringOrNull(map['exam_type_name']),
        classId: asIntOrNull(map['class_id']),
        className: asStringOrNull(map['class_name']),
        startDate: asDate(map['start_date']),
        endDate: asDate(map['end_date']),
        gradingSystemId: asIntOrNull(map['grading_system_id']),
        instructions: asStringOrNull(map['instructions']),
        subjectCount: asInt(map['subject_count']),
        resultCount: asInt(map['result_count']),
      );
}

@immutable
class ExamScheduleEntry {
  const ExamScheduleEntry({
    required this.id,
    required this.examId,
    required this.subjectId,
    required this.subjectName,
    required this.fullMark,
    required this.passMark,
    this.examDate,
    this.startTime,
    this.endTime,
    this.room,
  });

  final int id;
  final int examId;
  final int subjectId;
  final String subjectName;
  final double fullMark;
  final double passMark;
  final DateTime? examDate;
  final String? startTime;
  final String? endTime;
  final String? room;

  factory ExamScheduleEntry.fromMap(Map<String, Object?> map) => ExamScheduleEntry(
        id: asInt(map['id']),
        examId: asInt(map['exam_id']),
        subjectId: asInt(map['subject_id']),
        subjectName: asString(map['subject_name']),
        fullMark: asDouble(map['full_mark'], 100),
        passMark: asDouble(map['pass_mark'], 33),
        examDate: asDate(map['exam_date']),
        startTime: asStringOrNull(map['start_time']),
        endTime: asStringOrNull(map['end_time']),
        room: asStringOrNull(map['room']),
      );
}

@immutable
class GradingSystem {
  const GradingSystem({
    required this.id,
    required this.name,
    this.isDefault = false,
    this.description,
    this.scales = const <GradeScale>[],
  });

  final int id;
  final String name;
  final bool isDefault;
  final String? description;
  final List<GradeScale> scales;

  factory GradingSystem.fromMap(Map<String, Object?> map) => GradingSystem(
        id: asInt(map['id']),
        name: asString(map['name']),
        isDefault: asBool(map['is_default']),
        description: asStringOrNull(map['description']),
      );
}

@immutable
class GradeScale {
  const GradeScale({
    required this.id,
    required this.grade,
    required this.minPercent,
    required this.maxPercent,
    required this.gpa,
    this.remarks,
  });

  final int id;
  final String grade;
  final double minPercent;
  final double maxPercent;
  final double gpa;
  final String? remarks;

  factory GradeScale.fromMap(Map<String, Object?> map) => GradeScale(
        id: asInt(map['id']),
        grade: asString(map['grade']),
        minPercent: asDouble(map['min_percent']),
        maxPercent: asDouble(map['max_percent'], 100),
        gpa: asDouble(map['gpa']),
        remarks: asStringOrNull(map['remarks']),
      );
}

/// One subject line inside a marks entry sheet or a report card.
@immutable
class SubjectMark {
  const SubjectMark({
    required this.subjectId,
    required this.subjectName,
    required this.fullMark,
    required this.passMark,
    this.marks,
    this.isAbsent = false,
    this.remarks,
    this.grade,
    this.gpa = 0,
  });

  final int subjectId;
  final String subjectName;
  final double fullMark;
  final double passMark;
  final double? marks;
  final bool isAbsent;
  final String? remarks;
  final String? grade;
  final double gpa;

  bool get isEntered => marks != null || isAbsent;

  bool get isPassed => isAbsent ? false : (marks ?? 0) >= passMark;


  SubjectMark copyWith({double? marks, bool? isAbsent, String? grade, double? gpa, String? remarks}) =>
      SubjectMark(
        subjectId: subjectId,
        subjectName: subjectName,
        fullMark: fullMark,
        passMark: passMark,
        marks: marks ?? this.marks,
        isAbsent: isAbsent ?? this.isAbsent,
        remarks: remarks ?? this.remarks,
        grade: grade ?? this.grade,
        gpa: gpa ?? this.gpa,
      );

  factory SubjectMark.fromMap(Map<String, Object?> map) => SubjectMark(
        subjectId: asInt(map['subject_id']),
        subjectName: asString(map['subject_name']),
        fullMark: asDouble(map['full_mark'], 100),
        passMark: asDouble(map['pass_mark'], 33),
        marks: asDoubleOrNull(map['marks_obtained']),
        isAbsent: asBool(map['is_absent']),
        remarks: asStringOrNull(map['remarks']),
      );
}

/// One cell submitted from a marks-entry grid.
@immutable
class MarkEntry {
  const MarkEntry({
    required this.studentId,
    required this.subjectId,
    this.marks,
    this.isAbsent = false,
    this.remarks,
  });

  final int studentId;
  final int subjectId;
  final double? marks;
  final bool isAbsent;
  final String? remarks;
}

/// Marks grid payload: the exam, its scheduled subjects, the enrolled students
/// and any marks already recorded (keyed by `studentId:subjectId`).
@immutable
class MarksSheet {
  const MarksSheet({
    required this.exam,
    required this.subjects,
    required this.students,
    required this.marks,
  });

  final Examination exam;
  final List<SubjectMark> subjects;
  final List<Student> students;
  final Map<String, SubjectMark> marks;

  SubjectMark? markFor(int studentId, int subjectId) => marks['$studentId:$subjectId'];

  bool get isEmpty => subjects.isEmpty || students.isEmpty;
}

/// Computed result for one student in one examination.
@immutable
class StudentResult {
  const StudentResult({
    required this.studentId,
    required this.studentName,
    required this.subjects,
    required this.totalMarks,
    required this.totalFull,
    required this.percentage,
    required this.gpa,
    required this.grade,
    required this.failedSubjects,
    this.rollNo,
    this.className,
    this.sectionName,
    this.position = 0,
    this.remarks,
    this.studentUid,
  });


  final int studentId;
  final String studentName;
  final List<SubjectMark> subjects;
  final double totalMarks;
  final double totalFull;
  final double percentage;
  final double gpa;
  final String grade;
  final int failedSubjects;
  final int? rollNo;
  final String? className;
  final String? sectionName;
  final int position;
  final String? remarks;
  final String? studentUid;

  bool get isPassed => failedSubjects == 0;

  StudentResult copyWith({int? position, String? remarks}) => StudentResult(
        studentId: studentId,
        studentName: studentName,
        subjects: subjects,
        totalMarks: totalMarks,
        totalFull: totalFull,
        percentage: percentage,
        gpa: gpa,
        grade: grade,
        failedSubjects: failedSubjects,
        rollNo: rollNo,
        className: className,
        sectionName: sectionName,
        position: position ?? this.position,
        remarks: remarks ?? this.remarks,
        studentUid: studentUid,
      );
}
