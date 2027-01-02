import 'package:flutter/foundation.dart';

import 'map_utils.dart';

@immutable
class AttendanceEntry {
  const AttendanceEntry({
    required this.personId,
    required this.name,
    this.rollNo,
    this.status,
    this.remarks,
    this.label,
  });

  final int personId;
  final String name;
  final int? rollNo;
  final String? status;
  final String? remarks;
  final String? label;

  bool get isMarked => status != null;

  /// The marked entries of [edited] that differ from what was [loaded]. Saving only these keeps what
  /// another teacher changed on another device in the meantime.
  static List<AttendanceEntry> changed(List<AttendanceEntry> loaded, List<AttendanceEntry> edited) {
    final before = <int, AttendanceEntry>{for (final entry in loaded) entry.personId: entry};
    return <AttendanceEntry>[
      for (final entry in edited)
        if (entry.isMarked &&
            (entry.status != before[entry.personId]?.status || entry.remarks != before[entry.personId]?.remarks))
          entry,
    ];
  }

  AttendanceEntry copyWith({String? status, String? remarks}) => AttendanceEntry(
        personId: personId,
        name: name,
        rollNo: rollNo,
        status: status ?? this.status,
        remarks: remarks ?? this.remarks,
        label: label,
      );
}

@immutable
class AttendanceDaySummary {
  const AttendanceDaySummary({
    required this.date,
    required this.present,
    required this.absent,
    required this.late,
    required this.leave,
  });

  final DateTime date;
  final int present;
  final int absent;
  final int late;
  final int leave;

  int get total => present + absent + late + leave;
  double get presentRatio => total == 0 ? 0 : (present + late) / total;

  factory AttendanceDaySummary.fromMap(Map<String, Object?> map) => AttendanceDaySummary(
        date: asDate(map['date']) ?? DateTime.now(),
        present: asInt(map['present']),
        absent: asInt(map['absent']),
        late: asInt(map['late']),
        leave: asInt(map['leave']),
      );
}

@immutable
class AttendanceMonthlyRow {
  const AttendanceMonthlyRow({
    required this.studentId,
    required this.name,
    required this.present,
    required this.absent,
    required this.late,
    required this.leave,
    this.rollNo,
  });

  final int studentId;
  final String name;
  final int present;
  final int absent;
  final int late;
  final int leave;
  final int? rollNo;

  int get total => present + absent + late + leave;
  double get ratio => total == 0 ? 0 : (present + late) / total;

  factory AttendanceMonthlyRow.fromMap(Map<String, Object?> map) => AttendanceMonthlyRow(
        studentId: asInt(map['student_id']),
        name: asString(map['student_name']),
        present: asInt(map['present']),
        absent: asInt(map['absent']),
        late: asInt(map['late']),
        leave: asInt(map['leave']),
        rollNo: asIntOrNull(map['roll_no']),
      );
}

@immutable
class AttendanceStatusCount {
  const AttendanceStatusCount({required this.status, required this.count});

  final String status;
  final int count;

  factory AttendanceStatusCount.fromMap(Map<String, Object?> map) => AttendanceStatusCount(
        status: asString(map['status']),
        count: asInt(map['count']),
      );
}
