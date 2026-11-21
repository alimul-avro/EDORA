import 'package:flutter/foundation.dart';

import 'examination.dart';
import 'people.dart';
import 'system.dart';

@immutable
class MetricPoint {
  const MetricPoint({required this.label, required this.value});

  final String label;
  final double value;
}

@immutable
class ClassStrength {
  const ClassStrength({required this.className, required this.students});

  final String className;
  final int students;
}

@immutable
class DashboardData {
  const DashboardData({
    required this.totalStudents,
    required this.activeStudents,
    required this.totalTeachers,
    required this.totalStaff,
    required this.presentToday,
    required this.markedToday,
    required this.collectedThisMonth,
    required this.outstandingTotal,
    required this.expensesThisMonth,
    required this.collectionTrend,
    required this.classStrength,
    required this.recentAdmissions,
    required this.upcomingExams,
    required this.recentActivities,
    this.sessionName,
    this.sessionId,
  });

  final int totalStudents;
  final int activeStudents;
  final int totalTeachers;
  final int totalStaff;
  final int presentToday;
  final int markedToday;
  final double collectedThisMonth;
  final double outstandingTotal;
  final double expensesThisMonth;
  final List<MetricPoint> collectionTrend;
  final List<ClassStrength> classStrength;
  final List<Student> recentAdmissions;
  final List<Examination> upcomingExams;
  final List<AuditEntry> recentActivities;
  final String? sessionName;
  final int? sessionId;

  double get attendanceRatio => markedToday == 0 ? 0 : presentToday / markedToday;

  static const empty = DashboardData(
    totalStudents: 0,
    activeStudents: 0,
    totalTeachers: 0,
    totalStaff: 0,
    presentToday: 0,
    markedToday: 0,
    collectedThisMonth: 0,
    outstandingTotal: 0,
    expensesThisMonth: 0,
    collectionTrend: <MetricPoint>[],
    classStrength: <ClassStrength>[],
    recentAdmissions: <Student>[],
    upcomingExams: <Examination>[],
    recentActivities: <AuditEntry>[],
  );
}
