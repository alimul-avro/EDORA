import 'package:flutter/foundation.dart';

import '../utils/app_exceptions.dart';

/// Permission codes. Code strings are persisted in `roles.permissions`, so they
/// must stay stable once shipped.
abstract final class Perm {
  static const dashboardView = 'dashboard.view';

  static const studentsView = 'students.view';
  static const studentsManage = 'students.manage';

  static const admissionsView = 'admissions.view';
  static const admissionsManage = 'admissions.manage';

  static const guardiansView = 'guardians.view';
  static const guardiansManage = 'guardians.manage';

  static const employeesView = 'employees.view';
  static const employeesManage = 'employees.manage';

  static const academicsView = 'academics.view';
  static const academicsManage = 'academics.manage';

  static const attendanceView = 'attendance.view';
  static const attendanceMark = 'attendance.mark';
  static const attendanceCorrect = 'attendance.correct';

  static const examsView = 'exams.view';
  static const examsManage = 'exams.manage';
  static const examsMarks = 'exams.marks';

  static const resultsView = 'results.view';
  static const resultsPublish = 'results.publish';

  static const feesView = 'fees.view';
  static const feesManage = 'fees.manage';
  static const feesCollect = 'fees.collect';

  static const expensesView = 'expenses.view';
  static const expensesManage = 'expenses.manage';

  static const payrollView = 'payroll.view';
  static const payrollManage = 'payroll.manage';

  static const timetableView = 'timetable.view';
  static const timetableManage = 'timetable.manage';

  static const noticesView = 'notices.view';
  static const noticesManage = 'notices.manage';

  static const reportsView = 'reports.view';
  static const settingsManage = 'settings.manage';
  static const usersManage = 'users.manage';
  static const backupManage = 'backup.manage';
  static const auditView = 'audit.view';
  static const recordsDelete = 'records.delete';

  static const all = <String>[
    dashboardView,
    studentsView,
    studentsManage,
    admissionsView,
    admissionsManage,
    guardiansView,
    guardiansManage,
    employeesView,
    employeesManage,
    academicsView,
    academicsManage,
    attendanceView,
    attendanceMark,
    attendanceCorrect,
    examsView,
    examsManage,
    examsMarks,
    resultsView,
    resultsPublish,
    feesView,
    feesManage,
    feesCollect,
    expensesView,
    expensesManage,
    payrollView,
    payrollManage,
    timetableView,
    timetableManage,
    noticesView,
    noticesManage,
    reportsView,
    settingsManage,
    usersManage,
    backupManage,
    auditView,
    recordsDelete,
  ];
}

/// A permission with display metadata for the role editor.
class PermissionDef {
  const PermissionDef(this.code, this.label, this.group);

  final String code;
  final String label;
  final String group;
}

abstract final class PermissionCatalog {
  static const List<PermissionDef> items = <PermissionDef>[
    PermissionDef(Perm.dashboardView, 'View dashboard', 'General'),
    PermissionDef(Perm.reportsView, 'View reports & exports', 'General'),
    PermissionDef(Perm.studentsView, 'View students', 'Students'),
    PermissionDef(Perm.studentsManage, 'Create & edit students', 'Students'),
    PermissionDef(Perm.admissionsView, 'View admissions', 'Admissions'),
    PermissionDef(Perm.admissionsManage, 'Process admissions', 'Admissions'),
    PermissionDef(Perm.guardiansView, 'View guardians', 'Guardians'),
    PermissionDef(Perm.guardiansManage, 'Manage guardians', 'Guardians'),
    PermissionDef(Perm.employeesView, 'View teachers & staff', 'People'),
    PermissionDef(Perm.employeesManage, 'Manage teachers & staff', 'People'),
    PermissionDef(Perm.academicsView, 'View academics', 'Academics'),
    PermissionDef(Perm.academicsManage, 'Manage sessions, classes, subjects', 'Academics'),
    PermissionDef(Perm.attendanceView, 'View attendance', 'Attendance'),
    PermissionDef(Perm.attendanceMark, 'Mark attendance', 'Attendance'),
    PermissionDef(Perm.attendanceCorrect, 'Correct past attendance', 'Attendance'),
    PermissionDef(Perm.examsView, 'View examinations', 'Examinations'),
    PermissionDef(Perm.examsManage, 'Create examinations & schedules', 'Examinations'),
    PermissionDef(Perm.examsMarks, 'Enter marks', 'Examinations'),
    PermissionDef(Perm.resultsView, 'View results', 'Results'),
    PermissionDef(Perm.resultsPublish, 'Publish results & print report cards', 'Results'),
    PermissionDef(Perm.feesView, 'View fees & invoices', 'Finance'),
    PermissionDef(Perm.feesManage, 'Manage fee structures & invoices', 'Finance'),
    PermissionDef(Perm.feesCollect, 'Collect payments & issue receipts', 'Finance'),
    PermissionDef(Perm.expensesView, 'View expenses', 'Finance'),
    PermissionDef(Perm.expensesManage, 'Record expenses', 'Finance'),
    PermissionDef(Perm.payrollView, 'View payroll', 'Finance'),
    PermissionDef(Perm.payrollManage, 'Run payroll & payslips', 'Finance'),
    PermissionDef(Perm.timetableView, 'View timetable', 'Timetable'),
    PermissionDef(Perm.timetableManage, 'Edit timetable', 'Timetable'),
    PermissionDef(Perm.noticesView, 'View notices', 'Notices'),
    PermissionDef(Perm.noticesManage, 'Publish notices', 'Notices'),
    PermissionDef(Perm.settingsManage, 'Change school settings', 'System'),
    PermissionDef(Perm.usersManage, 'Manage users & roles', 'System'),
    PermissionDef(Perm.backupManage, 'Backup & restore', 'System'),
    PermissionDef(Perm.auditView, 'View audit log', 'System'),
    PermissionDef(Perm.recordsDelete, 'Delete records', 'System'),
  ];
}

/// A role definition used for first-run seeding and for the role editor.
class RoleSeed {
  const RoleSeed({
    required this.code,
    required this.name,
    required this.description,
    required this.permissions,
  });

  final String code;
  final String name;
  final String description;
  final List<String> permissions;
}

const List<RoleSeed> kDefaultRoles = <RoleSeed>[
  RoleSeed(
    code: 'administrator',
    name: 'Administrator',
    description: 'Full access to every module, user and backup operation.',
    permissions: Perm.all,
  ),
  RoleSeed(
    code: 'principal',
    name: 'Principal',
    description: 'School-wide academic and financial oversight, no user management.',
    permissions: <String>[
      Perm.dashboardView,
      Perm.reportsView,
      Perm.studentsView,
      Perm.studentsManage,
      Perm.admissionsView,
      Perm.admissionsManage,
      Perm.guardiansView,
      Perm.guardiansManage,
      Perm.employeesView,
      Perm.employeesManage,
      Perm.academicsView,
      Perm.academicsManage,
      Perm.attendanceView,
      Perm.attendanceMark,
      Perm.attendanceCorrect,
      Perm.examsView,
      Perm.examsManage,
      Perm.examsMarks,
      Perm.resultsView,
      Perm.resultsPublish,
      Perm.feesView,
      Perm.feesManage,
      Perm.expensesView,
      Perm.expensesManage,
      Perm.payrollView,
      Perm.timetableView,
      Perm.timetableManage,
      Perm.noticesView,
      Perm.noticesManage,
      Perm.auditView,
      Perm.recordsDelete,
    ],
  ),
  RoleSeed(
    code: 'teacher',
    name: 'Teacher',
    description: 'Classroom duties: attendance, marks and timetable.',
    permissions: <String>[
      Perm.dashboardView,
      Perm.studentsView,
      Perm.guardiansView,
      Perm.academicsView,
      Perm.attendanceView,
      Perm.attendanceMark,
      Perm.examsView,
      Perm.examsMarks,
      Perm.resultsView,
      Perm.timetableView,
      Perm.noticesView,
      Perm.reportsView,
    ],
  ),
  RoleSeed(
    code: 'accountant',
    name: 'Accountant',
    description: 'Fees, expenses, payroll and financial reporting.',
    permissions: <String>[
      Perm.dashboardView,
      Perm.reportsView,
      Perm.studentsView,
      Perm.feesView,
      Perm.feesManage,
      Perm.feesCollect,
      Perm.expensesView,
      Perm.expensesManage,
      Perm.payrollView,
      Perm.payrollManage,
      Perm.employeesView,
      Perm.noticesView,
    ],
  ),
  RoleSeed(
    code: 'office',
    name: 'Office staff',
    description: 'Front desk: admissions, student records and guardians.',
    permissions: <String>[
      Perm.dashboardView,
      Perm.reportsView,
      Perm.studentsView,
      Perm.studentsManage,
      Perm.admissionsView,
      Perm.admissionsManage,
      Perm.guardiansView,
      Perm.guardiansManage,
      Perm.academicsView,
      Perm.attendanceView,
      Perm.feesView,
      Perm.feesCollect,
      Perm.noticesView,
    ],
  ),
];

/// The identity of whoever is performing an action. Passed explicitly to every
/// repository mutation so permission checks run in the data layer, not only in
/// the widgets.
@immutable
class AuthContext {
  const AuthContext({
    required this.userId,
    required this.username,
    required this.fullName,
    required this.roleId,
    required this.roleCode,
    required this.roleName,
    required this.permissions,
    this.email,
    this.phone,
    this.mustChangePassword = false,
  });

  /// System actor used by bootstrap/background work and by tests.
  const AuthContext.system()
      : userId = 0,
        username = 'system',
        fullName = 'System',
        roleId = 0,
        roleCode = 'system',
        roleName = 'System',
        permissions = Perm.all,
        email = null,
        phone = null,
        mustChangePassword = false;

  final int userId;
  final String username;
  final String fullName;
  final int roleId;
  final String roleCode;
  final String roleName;
  final List<String> permissions;
  final String? email;
  final String? phone;
  final bool mustChangePassword;

  bool get isSystem => roleCode == 'system';

  /// Foreign keys to `users(id)` are nullable; background/system actions have
  /// no user row, so they store NULL instead of an invalid id.
  int? get userIdOrNull => userId == 0 ? null : userId;
  bool get isAdministrator => roleCode == 'administrator' || isSystem;

  bool can(String permission) => permissions.contains(permission);

  /// Throws [PermissionDeniedException] when the role lacks [permission].
  void require(String permission) {
    if (!can(permission)) throw PermissionDeniedException(permission);
  }

  bool canAny(Iterable<String> required) => required.any(can);

  /// Requires at least one of [required].
  void requireAny(Iterable<String> required) {
    if (!canAny(required)) throw PermissionDeniedException(required.join(' | '));
  }

  AuthContext copyWith({bool? mustChangePassword, List<String>? permissions}) {
    return AuthContext(
      userId: userId,
      username: username,
      fullName: fullName,
      roleId: roleId,
      roleCode: roleCode,
      roleName: roleName,
      permissions: permissions ?? this.permissions,
      email: email,
      phone: phone,
      mustChangePassword: mustChangePassword ?? this.mustChangePassword,
    );
  }
}
