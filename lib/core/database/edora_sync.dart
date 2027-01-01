import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common/sqlite_api.dart';

import '../constants/app_constants.dart';
import '../local_sync/db_sync.dart';
import '../local_sync/lan_transport.dart';
import '../local_sync/local_sync.dart';
import 'app_database.dart';

/// What EDORA shares between the devices of one school. The look of the app, who is signed in,
/// the audit log and the list of backups stay on each device.
const edoraSyncTables = <SyncTable>[
  SyncTable('roles', natural: ['code'], hubWins: true),
  SyncTable('users', natural: ['username'], local: {'last_login_at'}, hubWins: true),
  SyncTable('academic_sessions', natural: ['name'], hubWins: true),
  SyncTable('classes', natural: ['name']),
  SyncTable('sections', natural: ['class_id', 'name']),
  SyncTable('subjects', natural: ['class_id', 'name']),
  SyncTable('guardians'),
  SyncTable('students', files: {'photo_path'}, numbers: {'student_uid', 'admission_no'}),
  SyncTable('student_guardians'),
  SyncTable('enrollments', natural: ['student_id', 'session_id']),
  SyncTable('admission_applications', numbers: {'application_no'}),
  SyncTable('employees', files: {'photo_path'}, numbers: {'employee_code'}),
  SyncTable('employee_subjects'),
  SyncTable('section_teachers', natural: ['session_id', 'section_id']),
  SyncTable('student_attendance', natural: ['student_id', 'date']),
  SyncTable('employee_attendance', natural: ['employee_id', 'date']),
  SyncTable('grading_systems', natural: ['name'], hubWins: true),
  SyncTable('grade_scales', natural: ['system_id', 'grade'], hubWins: true),
  SyncTable('exam_types', natural: ['name'], hubWins: true),
  SyncTable('examinations', natural: ['session_id', 'name']),
  SyncTable('exam_schedules', natural: ['exam_id', 'subject_id']),
  SyncTable('results', natural: ['exam_id', 'student_id', 'subject_id']),
  SyncTable('fee_categories', natural: ['name'], hubWins: true),
  SyncTable('fee_structures', natural: ['session_id', 'class_id', 'fee_category_id']),
  // Two devices can each make the invoices of a month. That is one invoice per student.
  SyncTable('fee_invoices', natural: ['student_id', 'fee_category_id', 'period_label'], numbers: {'invoice_no'}),
  SyncTable('fee_payments', numbers: {'receipt_no'}),
  SyncTable('fee_discounts'),
  SyncTable('expense_categories', natural: ['name'], hubWins: true),
  SyncTable('expenses', files: {'attachment_path'}),
  SyncTable('salary_structures', natural: ['employee_id']),
  SyncTable('payroll_runs', natural: ['period']),
  SyncTable('payroll_items', natural: ['run_id', 'employee_id']),
  SyncTable('timetable_slots', natural: ['session_id', 'section_id', 'day_of_week', 'period_no']),
  SyncTable('notices'),
  SyncTable('counters', highest: {'value'}),
  SyncTable(
    'app_settings',
    onlyKeys: {
      SettingKeys.currencyCode,
      SettingKeys.currencySymbol,
      SettingKeys.dateFormat,
      SettingKeys.schoolName,
      SettingKeys.schoolNameBn,
      SettingKeys.schoolAddress,
      SettingKeys.schoolPhone,
      SettingKeys.schoolEmail,
      SettingKeys.principalName,
      SettingKeys.defaultGradingSystemId,
    },
    typedRefs: {
      'value': (type: 'key', tables: {SettingKeys.defaultGradingSystemId: 'grading_systems'}),
    },
    local: {'updated_at'},
    hubWins: true,
  ),
];

const edoraLanApp = LanApp(id: 'edora', name: 'EDORA', port: 47833, schema: AppInfo.schemaVersion);

/// Two devices can each take a payment for the same invoice while they are apart, or each choose
/// a current session. Then the newer row alone is not right.
Future<void> correctEdoraRows(SyncDb tx, Set<String> tables) async {
  if (tables.contains('fee_invoices') || tables.contains('fee_payments')) {
    const paid = '(SELECT ROUND(COALESCE(SUM(p.amount), 0), 2) FROM fee_payments p WHERE p.invoice_id = fee_invoices.id AND p.is_reversed = 0)';
    const payable = 'ROUND(amount - discount + fine, 2)';
    await tx.execute('''
      UPDATE fee_invoices SET
        paid_amount = $paid,
        status = CASE WHEN status = '${StatusCodes.cancelled}' THEN status
          WHEN $payable <= 0 THEN '${StatusCodes.paid}'
          WHEN $paid <= 0 THEN '${StatusCodes.due}'
          WHEN $paid >= $payable - 0.009 THEN '${StatusCodes.paid}'
          ELSE '${StatusCodes.partial}' END
      WHERE ABS(paid_amount - $paid) > 0.004
    ''');
  }
  for (final (table, flag, order) in const <(String, String, String)>[
    ('academic_sessions', 'is_current', 'start_date DESC, name'),
    ('grading_systems', 'is_default', 'name'),
  ]) {
    if (!tables.contains(table)) continue;
    await tx.execute('UPDATE $table SET $flag = 0 WHERE $flag = 1 AND id <> (SELECT id FROM $table WHERE $flag = 1 ORDER BY $order LIMIT 1)');
  }
}

LocalSync edoraSync(
  AppDatabase database, {
  void Function()? onApplied,
  Future<Directory> Function()? directory,
  bool testNetwork = false,
  bool? isPhone,
  int? port,
}) =>
    LocalSync(
      app: edoraLanApp,
      tables: edoraSyncTables,
      db: () async => SqfliteSyncDb(database.db),
      directory: directory ?? () async => Directory(p.join((await getApplicationSupportDirectory()).path, 'local_sync')),
      afterApply: correctEdoraRows,
      onApplied: onApplied,
      testNetwork: testNetwork,
      isPhone: isPhone,
      port: port,
    );

/// Lets sync use the app's own sqflite connection.
class SqfliteSyncDb implements SyncDb {
  SqfliteSyncDb(this._db);
  final DatabaseExecutor _db;

  @override
  Future<List<Row>> select(String sql, [List<Object?> args = const <Object?>[]]) => _db.rawQuery(sql, args);

  @override
  Future<void> execute(String sql, [List<Object?> args = const <Object?>[]]) => _db.execute(sql, args);

  @override
  Future<T> transaction<T>(Future<T> Function(SyncDb tx) work) {
    final db = _db;
    return db is Database ? db.transaction((txn) => work(SqfliteSyncDb(txn))) : work(this);
  }
}
