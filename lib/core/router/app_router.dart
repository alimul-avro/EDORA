import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/academics/presentation/academics_screen.dart';
import '../../features/admissions/presentation/admissions_screen.dart';
import '../../features/attendance/presentation/attendance_screen.dart';
import '../../features/authentication/presentation/forbidden_screen.dart';
import '../../features/authentication/presentation/login_screen.dart';
import '../../features/authentication/presentation/setup_screen.dart';
import '../../features/backup/presentation/backup_screen.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/examinations/presentation/examinations_screen.dart';
import '../../features/examinations/presentation/marks_entry_screen.dart';
import '../../features/expenses/presentation/expenses_screen.dart';
import '../../features/fees/presentation/fees_screen.dart';
import '../../features/guardians/presentation/guardians_screen.dart';
import '../../features/notices/presentation/notices_screen.dart';
import '../../features/payroll/presentation/payroll_screen.dart';
import '../../features/reports/presentation/reports_screen.dart';
import '../../features/results/presentation/results_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/students/presentation/student_profile_screen.dart';
import '../../features/students/presentation/students_screen.dart';
import '../../features/teachers/presentation/employees_screen.dart';
import '../../features/timetable/presentation/timetable_screen.dart';
import '../../shared/widgets/app_shell.dart';
import '../../shared/widgets/leave_guard.dart';
import '../security/permissions.dart';
import '../services/bootstrap_scope.dart';
import '../../features/authentication/presentation/auth_providers.dart';

/// Route table with permission metadata. The redirect below refuses a route the
/// signed-in role may not open, so deep links cannot bypass navigation rules.
class AppRoutes {
  static const login = '/login';
  static const setup = '/setup';
  static const forbidden = '/forbidden';
  static const dashboard = '/dashboard';

  static const Map<String, String> permissions = <String, String>{
    dashboard: Perm.dashboardView,
    '/students': Perm.studentsView,
    '/admissions': Perm.admissionsView,
    '/guardians': Perm.guardiansView,
    '/teachers': Perm.employeesView,
    '/staff': Perm.employeesView,
    '/academics': Perm.academicsView,
    '/attendance': Perm.attendanceView,
    '/examinations': Perm.examsView,
    '/results': Perm.resultsView,
    '/fees': Perm.feesView,
    '/expenses': Perm.expensesView,
    '/payroll': Perm.payrollView,
    '/timetable': Perm.timetableView,
    '/notices': Perm.noticesView,
    '/reports': Perm.reportsView,
    '/settings': Perm.settingsManage,
    '/backup': Perm.backupManage,
  };
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(authControllerProvider, (previous, next) => refresh.value++);
  ref.listen(needsSetupProvider, (previous, next) => refresh.value++);
  ref.onDispose(refresh.dispose);

  // Who signed out can't go back to the sheet, so there is nothing to ask.
  FutureOr<bool> mayLeave(BuildContext context, GoRouterState state) =>
      ref.read(authControllerProvider) == null ? true : ref.read(leaveGuardProvider).mayLeave();

  return GoRouter(
    initialLocation: AppRoutes.dashboard,
    refreshListenable: refresh,
    redirect: (context, state) {
      final needsSetup = ref.read(needsSetupProvider);
      final actor = ref.read(authControllerProvider);
      final location = state.matchedLocation;

      if (needsSetup) {
        return location == AppRoutes.setup ? null : AppRoutes.setup;
      }
      if (actor == null) {
        return location == AppRoutes.login ? null : AppRoutes.login;
      }
      if (location == AppRoutes.login || location == AppRoutes.setup) {
        return AppRoutes.dashboard;
      }
      final required = _permissionFor(location);
      if (required != null && !actor.can(required)) return AppRoutes.forbidden;
      return null;
    },
    routes: <RouteBase>[
      GoRoute(path: AppRoutes.login, builder: (context, state) => const LoginScreen()),
      GoRoute(path: AppRoutes.setup, builder: (context, state) => const SetupScreen()),
      GoRoute(path: AppRoutes.forbidden, builder: (context, state) => const ForbiddenScreen()),
      ShellRoute(
        builder: (context, state, child) => AppShell(location: state.matchedLocation, child: child),
        routes: <RouteBase>[
          GoRoute(path: AppRoutes.dashboard, builder: (context, state) => const DashboardScreen()),
          GoRoute(
            path: '/students',
            builder: (context, state) => const StudentsScreen(),
            routes: <RouteBase>[
              GoRoute(
                path: ':id',
                builder: (context, state) => StudentProfileScreen(
                  studentId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
                ),
              ),
            ],
          ),
          GoRoute(path: '/admissions', builder: (context, state) => const AdmissionsScreen()),
          GoRoute(path: '/guardians', builder: (context, state) => const GuardiansScreen()),
          GoRoute(path: '/teachers', builder: (context, state) => const EmployeesScreen(teachersOnly: true)),
          GoRoute(path: '/staff', builder: (context, state) => const EmployeesScreen(teachersOnly: false)),
          GoRoute(path: '/academics', builder: (context, state) => const AcademicsScreen()),
          GoRoute(path: '/attendance', onExit: mayLeave, builder: (context, state) => const AttendanceScreen()),
          GoRoute(
            path: '/examinations',
            builder: (context, state) => const ExaminationsScreen(),
            routes: <RouteBase>[
              GoRoute(
                path: ':id/marks',
                onExit: mayLeave,
                builder: (context, state) => MarksEntryScreen(
                  examId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
                ),
              ),
            ],
          ),
          GoRoute(path: '/results', builder: (context, state) => const ResultsScreen()),
          GoRoute(path: '/fees', builder: (context, state) => const FeesScreen()),
          GoRoute(path: '/expenses', builder: (context, state) => const ExpensesScreen()),
          GoRoute(path: '/payroll', builder: (context, state) => const PayrollScreen()),
          GoRoute(path: '/timetable', builder: (context, state) => const TimetableScreen()),
          GoRoute(path: '/notices', builder: (context, state) => const NoticesScreen()),
          GoRoute(path: '/reports', builder: (context, state) => const ReportsScreen()),
          GoRoute(path: '/settings', builder: (context, state) => const SettingsScreen()),
          GoRoute(path: '/backup', builder: (context, state) => const BackupScreen()),
        ],
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text('404 — ${state.uri}', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => context.go(AppRoutes.dashboard),
              child: const Text('Back to dashboard'),
            ),
          ],
        ),
      ),
    ),
  );
});

String? _permissionFor(String location) {
  if (location.startsWith('/students')) return Perm.studentsView;
  if (location.startsWith('/examinations')) return Perm.examsView;
  return AppRoutes.permissions[location];
}
