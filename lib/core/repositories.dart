import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/admissions/data/admissions_repository.dart';
import '../features/attendance/data/attendance_repository.dart';
import '../features/dashboard/data/dashboard_repository.dart';
import '../features/examinations/data/examinations_repository.dart';
import '../features/expenses/data/expenses_repository.dart';
import '../features/fees/data/fees_repository.dart';
import '../features/guardians/data/guardians_repository.dart';
import '../features/notices/data/notices_repository.dart';
import '../features/payroll/data/payroll_repository.dart';
import '../features/reports/data/reports_repository.dart';
import '../features/results/data/results_repository.dart';
import '../features/students/data/students_repository.dart';
import '../features/teachers/data/employees_repository.dart';
import '../features/timetable/data/timetable_repository.dart';
import 'providers.dart';
import 'services/backup_service.dart';

/// Composition root for the data layer. Screens depend on these providers rather
/// than constructing repositories, which keeps the audit trail and settings
/// wiring in one place.
final studentsRepositoryProvider = Provider<StudentsRepository>(
  (ref) => StudentsRepository(ref.watch(databaseProvider), ref.watch(auditServiceProvider)),
);

final guardiansRepositoryProvider = Provider<GuardiansRepository>(
  (ref) => GuardiansRepository(ref.watch(databaseProvider), ref.watch(auditServiceProvider)),
);

final admissionsRepositoryProvider = Provider<AdmissionsRepository>(
  (ref) => AdmissionsRepository(ref.watch(databaseProvider), ref.watch(auditServiceProvider)),
);

final employeesRepositoryProvider = Provider<EmployeesRepository>(
  (ref) => EmployeesRepository(ref.watch(databaseProvider), ref.watch(auditServiceProvider)),
);

final attendanceRepositoryProvider = Provider<AttendanceRepository>(
  (ref) => AttendanceRepository(ref.watch(databaseProvider), ref.watch(auditServiceProvider)),
);

final examinationsRepositoryProvider = Provider<ExaminationsRepository>(
  (ref) => ExaminationsRepository(ref.watch(databaseProvider), ref.watch(auditServiceProvider)),
);

final resultsRepositoryProvider = Provider<ResultsRepository>(
  (ref) => ResultsRepository(ref.watch(databaseProvider)),
);

final feesRepositoryProvider = Provider<FeesRepository>(
  (ref) => FeesRepository(ref.watch(databaseProvider), ref.watch(auditServiceProvider)),
);

final expensesRepositoryProvider = Provider<ExpensesRepository>(
  (ref) => ExpensesRepository(ref.watch(databaseProvider), ref.watch(auditServiceProvider)),
);

final payrollRepositoryProvider = Provider<PayrollRepository>(
  (ref) => PayrollRepository(ref.watch(databaseProvider), ref.watch(auditServiceProvider)),
);

final timetableRepositoryProvider = Provider<TimetableRepository>(
  (ref) => TimetableRepository(ref.watch(databaseProvider), ref.watch(auditServiceProvider)),
);

final noticesRepositoryProvider = Provider<NoticesRepository>(
  (ref) => NoticesRepository(ref.watch(databaseProvider), ref.watch(auditServiceProvider)),
);

final dashboardRepositoryProvider = Provider<DashboardRepository>(
  (ref) => DashboardRepository(ref.watch(databaseProvider)),
);

final reportsRepositoryProvider = Provider<ReportsRepository>(
  (ref) => ReportsRepository(
    ref.watch(databaseProvider),
    ref.watch(feesRepositoryProvider),
    ref.watch(expensesRepositoryProvider),
    ref.watch(payrollRepositoryProvider),
    ref.watch(resultsRepositoryProvider),
  ),
);

final backupServiceProvider = Provider<BackupService>(
  (ref) => BackupService(ref.watch(databaseProvider)),
);
