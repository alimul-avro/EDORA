import 'package:flutter/foundation.dart';

import 'map_utils.dart';

@immutable
class AcademicSession {
  const AcademicSession({
    required this.id,
    required this.name,
    required this.startDate,
    required this.endDate,
    this.isCurrent = false,
    this.isClosed = false,
  });

  final int id;
  final String name;
  final DateTime startDate;
  final DateTime endDate;
  final bool isCurrent;
  final bool isClosed;

  factory AcademicSession.fromMap(Map<String, Object?> map) => AcademicSession(
        id: asInt(map['id']),
        name: asString(map['name']),
        startDate: asDate(map['start_date']) ?? DateTime(2000),
        endDate: asDate(map['end_date']) ?? DateTime(2000),
        isCurrent: asBool(map['is_current']),
        isClosed: asBool(map['is_closed']),
      );
}

@immutable
class SchoolClass {
  const SchoolClass({
    required this.id,
    required this.name,
    this.code,
    this.levelOrder = 0,
    this.description,
    this.sections = const <Section>[],
    this.studentCount = 0,
  });

  final int id;
  final String name;
  final String? code;
  final int levelOrder;
  final String? description;
  final List<Section> sections;
  final int studentCount;

  factory SchoolClass.fromMap(Map<String, Object?> map) => SchoolClass(
        id: asInt(map['id']),
        name: asString(map['name']),
        code: asStringOrNull(map['code']),
        levelOrder: asInt(map['level_order']),
        description: asStringOrNull(map['description']),
        studentCount: asInt(map['student_count']),
      );
}

@immutable
class Section {
  const Section({
    required this.id,
    required this.classId,
    required this.name,
    this.capacity,
    this.room,
    this.className,
  });

  final int id;
  final int classId;
  final String name;
  final int? capacity;
  final String? room;
  final String? className;

  String get label => className == null ? name : '$className · $name';

  factory Section.fromMap(Map<String, Object?> map) => Section(
        id: asInt(map['id']),
        classId: asInt(map['class_id']),
        name: asString(map['name']),
        capacity: asIntOrNull(map['capacity']),
        room: asStringOrNull(map['room']),
        className: asStringOrNull(map['class_name']),
      );
}

@immutable
class Subject {
  const Subject({
    required this.id,
    required this.name,
    required this.fullMark,
    required this.passMark,
    this.code,
    this.classId,
    this.className,
    this.isElective = false,
  });

  final int id;
  final String name;
  final double fullMark;
  final double passMark;
  final String? code;
  final int? classId;
  final String? className;
  final bool isElective;

  factory Subject.fromMap(Map<String, Object?> map) => Subject(
        id: asInt(map['id']),
        name: asString(map['name']),
        fullMark: asDouble(map['full_mark'], 100),
        passMark: asDouble(map['pass_mark'], 33),
        code: asStringOrNull(map['code']),
        classId: asIntOrNull(map['class_id']),
        className: asStringOrNull(map['class_name']),
        isElective: asBool(map['is_elective']),
      );
}

@immutable
class Enrollment {
  const Enrollment({
    required this.id,
    required this.studentId,
    required this.sessionId,
    required this.classId,
    required this.status,
    required this.enrolledOn,
    this.sectionId,
    this.rollNo,
    this.studentName,
    this.className,
    this.sectionName,
    this.sessionName,
    this.studentUid,
    this.completedOn,
  });

  final int id;
  final int studentId;
  final int sessionId;
  final int classId;
  final String status;
  final DateTime enrolledOn;
  final int? sectionId;
  final int? rollNo;
  final String? studentName;
  final String? className;
  final String? sectionName;
  final String? sessionName;
  final String? studentUid;
  final DateTime? completedOn;

  factory Enrollment.fromMap(Map<String, Object?> map) => Enrollment(
        id: asInt(map['id']),
        studentId: asInt(map['student_id']),
        sessionId: asInt(map['session_id']),
        classId: asInt(map['class_id']),
        status: asString(map['status'], 'enrolled'),
        enrolledOn: asDate(map['enrolled_on']) ?? DateTime.now(),
        sectionId: asIntOrNull(map['section_id']),
        rollNo: asIntOrNull(map['roll_no']),
        studentName: asStringOrNull(map['student_name']),
        className: asStringOrNull(map['class_name']),
        sectionName: asStringOrNull(map['section_name']),
        sessionName: asStringOrNull(map['session_name']),
        studentUid: asStringOrNull(map['student_uid']),
        completedOn: asDate(map['completed_on']),
      );
}

/// Option row used by dropdowns built from the academic tables.
@immutable
class LookupOption {
  const LookupOption({required this.id, required this.label, this.parentId, this.extra});

  final int id;
  final String label;
  final int? parentId;
  final num? extra;

  @override
  bool operator ==(Object other) => other is LookupOption && other.id == id && other.label == label;

  @override
  int get hashCode => Object.hash(id, label);
}
