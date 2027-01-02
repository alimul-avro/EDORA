import '../../../core/database/app_database.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/dashboard.dart';
import '../../../shared/models/examination.dart';
import '../../../shared/models/map_utils.dart';
import '../../../shared/models/people.dart';
import '../../../shared/models/system.dart';

/// One aggregate query plan for the dashboard. Every number is computed from the
/// database; nothing on this screen is static demo data.
class DashboardRepository {
  DashboardRepository(this._db);

  final AppDatabase _db;

  Future<DashboardData> load({int? sessionId, String? sessionName}) async {
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);
    final monthEnd = DateTime(now.year, now.month + 1, 0);
    final today = Formatters.isoDate(now);

    final studentCounts = (await _db.db.rawQuery('''
      SELECT COUNT(*) AS total,
             SUM(CASE WHEN status = 'active' THEN 1 ELSE 0 END) AS active
      FROM students WHERE status != 'archived'
    ''')).first;

    final teacherCount = await _db.count("SELECT COUNT(*) FROM employees WHERE type = 'teacher' AND employment_status != 'terminated'");
    final staffCount = await _db.count("SELECT COUNT(*) FROM employees WHERE type != 'teacher' AND employment_status != 'terminated'");

    final attendance = (await _db.db.rawQuery(
      '''
      SELECT SUM(CASE WHEN status = 'present' THEN 1 ELSE 0 END) AS present,
             COUNT(*) AS marked
      FROM student_attendance WHERE date = ?
      ''',
      <Object?>[today],
    )).first;

    final collected = (await _db.db.rawQuery(
      'SELECT COALESCE(SUM(amount), 0) AS total FROM fee_payments WHERE is_reversed = 0 AND paid_on BETWEEN ? AND ?',
      <Object?>[Formatters.isoDate(monthStart), Formatters.isoDate(monthEnd)],
    )).first;

    final invoiced = (await _db.db.rawQuery(
      '''
      SELECT COALESCE(SUM(amount - discount + fine), 0) AS payable,
             COALESCE(SUM(paid_amount), 0) AS paid
      FROM fee_invoices WHERE status != 'cancelled'
      ''',
    )).first;

    final expenses = (await _db.db.rawQuery(
      'SELECT COALESCE(SUM(amount), 0) AS total FROM expenses WHERE expense_date BETWEEN ? AND ?',
      <Object?>[Formatters.isoDate(monthStart), Formatters.isoDate(monthEnd)],
    )).first;

    // Collection trend: the last six months, also those without a payment.
    final months = <String>[
      for (var back = 5; back >= 0; back--) Formatters.isoDate(DateTime(now.year, now.month - back)).substring(0, 7),
    ];
    final trendRows = await _db.db.rawQuery(
      '''
      SELECT substr(paid_on, 1, 7) AS month, COALESCE(SUM(amount), 0) AS total
      FROM fee_payments WHERE is_reversed = 0 AND paid_on BETWEEN ? AND ?
      GROUP BY month
      ''',
      <Object?>['${months.first}-01', Formatters.isoDate(monthEnd)],
    );
    final paidIn = <String, double>{for (final row in trendRows) asString(row['month']): asDouble(row['total'])};
    final trend = paidIn.isEmpty
        ? const <MetricPoint>[]
        : <MetricPoint>[for (final month in months) MetricPoint(label: month, value: paidIn[month] ?? 0)];

    final classRows = await _db.db.rawQuery('''
      SELECT c.name, COUNT(s.id) AS students
      FROM classes c LEFT JOIN students s ON s.current_class_id = c.id AND s.status = 'active'
      GROUP BY c.id ORDER BY c.level_order, c.name
    ''');
    final classStrength = classRows
        .map((row) => ClassStrength(className: asString(row['name']), students: asInt(row['students'])))
        .toList(growable: false);

    final recentStudentRows = await _db.db.rawQuery('''
      SELECT s.*, c.name AS class_name, sec.name AS section_name
      FROM students s
      LEFT JOIN classes c ON c.id = s.current_class_id
      LEFT JOIN sections sec ON sec.id = s.current_section_id
      ORDER BY s.admission_date DESC, s.id DESC LIMIT 5
    ''');

    final examRows = await _db.db.rawQuery('''
      SELECT x.*, t.name AS exam_type_name, c.name AS class_name, 0 AS subject_count, 0 AS result_count
      FROM examinations x
      LEFT JOIN exam_types t ON t.id = x.exam_type_id
      LEFT JOIN classes c ON c.id = x.class_id
      WHERE x.status IN ('scheduled','ongoing')
      ORDER BY x.start_date IS NULL, x.start_date LIMIT 5
    ''');

    final activityRows = await _db.db.query('audit_logs', orderBy: 'created_at DESC, id DESC', limit: 8);

    return DashboardData(
      totalStudents: asInt(studentCounts['total']),
      activeStudents: asInt(studentCounts['active']),
      totalTeachers: teacherCount,
      totalStaff: staffCount,
      presentToday: asInt(attendance['present']),
      markedToday: asInt(attendance['marked']),
      collectedThisMonth: roundMoney(asDouble(collected['total'])),
      outstandingTotal: roundMoney(asDouble(invoiced['payable']) - asDouble(invoiced['paid'])),
      expensesThisMonth: roundMoney(asDouble(expenses['total'])),
      collectionTrend: trend,
      classStrength: classStrength,
      recentAdmissions: recentStudentRows.map(Student.fromMap).toList(growable: false),
      upcomingExams: examRows.map(Examination.fromMap).toList(growable: false),
      recentActivities: activityRows.map(AuditEntry.fromMap).toList(growable: false),
      sessionId: sessionId,
      sessionName: sessionName,
    );
  }
}
