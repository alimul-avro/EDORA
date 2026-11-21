import '../../../core/database/app_database.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/map_utils.dart';
import '../../../shared/models/report.dart';
import '../../expenses/data/expenses_repository.dart';
import '../../fees/data/fees_repository.dart';
import '../../payroll/data/payroll_repository.dart';
import '../../results/domain/result_calculator.dart';
import '../../results/data/results_repository.dart';

/// Every report in the centre is produced here as a [ReportTable], which the UI
/// can preview, print to PDF or export to CSV/Excel without duplicating logic.
class ReportsRepository {
  ReportsRepository(
    this._db,
    this._fees,
    this._expenses,
    this._payroll,
    this._results,
  );

  final AppDatabase _db;
  final FeesRepository _fees;
  final ExpensesRepository _expenses;
  final PayrollRepository _payroll;
  final ResultsRepository _results;

  Future<ReportTable> build(
    ReportKind kind, {
    required Formatters formatters,
    DateTime? from,
    DateTime? to,
    int? classId,
    int? sectionId,
    int? examId,
    String? period,
    String? sessionName,
  }) async {
    switch (kind) {
      case ReportKind.students:
        return _students(formatters, classId: classId);
      case ReportKind.admissions:
        return _admissions(formatters, from: from, to: to);
      case ReportKind.attendance:
        return _attendance(formatters, from: from, to: to);
      case ReportKind.examinations:
        return _examinations(formatters);
      case ReportKind.results:
        return _resultsReport(formatters, examId: examId, sectionId: sectionId);
      case ReportKind.performance:
        return _performance(formatters, examId: examId);
      case ReportKind.fees:
        return _feeCollection(formatters, from: from, to: to);
      case ReportKind.outstanding:
        return _outstanding(formatters);
      case ReportKind.expenses:
        return _expenseReport(formatters, from: from, to: to);
      case ReportKind.payroll:
        return _payrollReport(formatters, period: period);
    }
  }

  Future<ReportTable> _students(Formatters fmt, {int? classId}) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT s.student_uid, s.admission_no, s.full_name, s.gender, c.name AS class_name,
             sec.name AS section_name, s.phone, s.status, s.admission_date
      FROM students s
      LEFT JOIN classes c ON c.id = s.current_class_id
      LEFT JOIN sections sec ON sec.id = s.current_section_id
      WHERE s.status != 'archived' ${classId == null ? '' : 'AND s.current_class_id = ?'}
      ORDER BY c.level_order, sec.name, s.full_name
      ''',
      classId == null ? null : <Object?>[classId],
    );
    return ReportTable(
      title: 'Student list',
      columns: <String>['ID', 'Admission no.', 'Name', 'Gender', 'Class', 'Section', 'Phone', 'Status'],
      rows: rows
          .map((r) => <String>[
                asString(r['student_uid']),
                asString(r['admission_no']),
                asString(r['full_name']),
                asString(r['gender'], '—'),
                asString(r['class_name'], '—'),
                asString(r['section_name'], '—'),
                asString(r['phone'], '—'),
                asString(r['status']),
              ])
          .toList(growable: false),
      footer: <String>['', '', '${fmt.number(rows.length)} students', '', '', '', '', ''],
    );
  }

  Future<ReportTable> _admissions(Formatters fmt, {DateTime? from, DateTime? to}) async {
    final start = from ?? DateTime(DateTime.now().year, 1, 1);
    final end = to ?? DateTime.now();
    final rows = await _db.db.rawQuery(
      '''
      SELECT a.application_no, a.applicant_name, a.guardian_name, c.name AS class_name, a.applied_on,
             a.status, s.admission_no
      FROM admission_applications a
      LEFT JOIN classes c ON c.id = a.desired_class_id
      LEFT JOIN students s ON s.id = a.student_id
      WHERE a.applied_on BETWEEN ? AND ?
      ORDER BY a.applied_on DESC
      ''',
      <Object?>[Formatters.isoDate(start), Formatters.isoDate(end)],
    );
    return ReportTable(
      title: 'Admission report',
      subtitle: '${fmt.date(start)} — ${fmt.date(end)}',
      columns: <String>['Application', 'Applicant', 'Guardian', 'Class', 'Applied', 'Status', 'Admission no.'],
      rows: rows
          .map((r) => <String>[
                asString(r['application_no']),
                asString(r['applicant_name']),
                asString(r['guardian_name'], '—'),
                asString(r['class_name'], '—'),
                fmt.date(Formatters.tryParseDate(asStringOrNull(r['applied_on']))),
                asString(r['status']),
                asString(r['admission_no'], '—'),
              ])
          .toList(growable: false),
      footer: <String>['', '${fmt.number(rows.length)} applications', '', '', '', '', ''],
    );
  }

  Future<ReportTable> _attendance(Formatters fmt, {DateTime? from, DateTime? to}) async {
    final start = from ?? DateTime(DateTime.now().year, DateTime.now().month, 1);
    final end = to ?? DateTime.now();
    final rows = await _db.db.rawQuery(
      '''
      SELECT a.date, s.full_name, s.student_uid, c.name AS class_name, sec.name AS section_name, a.status
      FROM student_attendance a
      JOIN students s ON s.id = a.student_id
      LEFT JOIN students st ON st.id = s.id
      LEFT JOIN classes c ON c.id = st.current_class_id
      LEFT JOIN sections sec ON sec.id = st.current_section_id
      WHERE a.date BETWEEN ? AND ?
      ORDER BY a.date DESC, s.full_name LIMIT 1000
      ''',
      <Object?>[Formatters.isoDate(start), Formatters.isoDate(end)],
    );
    return ReportTable(
      title: 'Attendance report',
      subtitle: '${fmt.date(start)} — ${fmt.date(end)}',
      columns: <String>['Date', 'Student', 'ID', 'Class', 'Section', 'Status'],
      rows: rows
          .map((r) => <String>[
                fmt.date(Formatters.tryParseDate(asStringOrNull(r['date']))),
                asString(r['full_name']),
                asString(r['student_uid']),
                asString(r['class_name'], '—'),
                asString(r['section_name'], '—'),
                asString(r['status']),
              ])
          .toList(growable: false),
      footer: <String>['', '${fmt.number(rows.length)} records', '', '', '', ''],
    );
  }

  Future<ReportTable> _examinations(Formatters fmt) async {
    final rows = await _db.db.rawQuery('''
      SELECT x.name, t.name AS exam_type, c.name AS class_name, x.start_date, x.end_date, x.status,
             (SELECT COUNT(*) FROM exam_schedules s WHERE s.exam_id = x.id) AS subjects,
             (SELECT COUNT(*) FROM results r WHERE r.exam_id = x.id) AS marks
      FROM examinations x
      LEFT JOIN exam_types t ON t.id = x.exam_type_id
      LEFT JOIN classes c ON c.id = x.class_id
      ORDER BY x.start_date DESC
    ''');
    return ReportTable(
      title: 'Examination report',
      columns: <String>['Examination', 'Type', 'Class', 'Start', 'End', 'Subjects', 'Marks entered', 'Status'],
      rows: rows
          .map((r) => <String>[
                asString(r['name']),
                asString(r['exam_type'], '—'),
                asString(r['class_name'], 'All'),
                fmt.date(Formatters.tryParseDate(asStringOrNull(r['start_date']))),
                fmt.date(Formatters.tryParseDate(asStringOrNull(r['end_date']))),
                fmt.number(asInt(r['subjects'])),
                fmt.number(asInt(r['marks'])),
                asString(r['status']),
              ])
          .toList(growable: false),
    );
  }

  Future<ReportTable> _resultsReport(Formatters fmt, {int? examId, int? sectionId}) async {
    if (examId == null) return ReportTable.empty;
    final results = await _results.forExam(examId: examId, sectionId: sectionId);
    final exam = await _db.db.query('examinations', where: 'id = ?', whereArgs: <Object?>[examId]);
    final name = exam.isEmpty ? 'Results' : asString(exam.first['name']);
    return ReportTable(
      title: 'Result report — $name',
      columns: <String>['Position', 'Roll', 'Student', 'Total', 'Full', 'Percentage', 'GPA', 'Grade', 'Result'],
      rows: results
          .map((r) => <String>[
                fmt.number(r.position),
                r.rollNo == null ? '—' : fmt.number(r.rollNo!),
                r.studentName,
                fmt.number(r.totalMarks, decimals: 0),
                fmt.number(r.totalFull, decimals: 0),
                fmt.percent(r.percentage / 100),
                fmt.number(r.gpa, decimals: 2),
                r.grade,
                r.isPassed ? 'Passed' : 'Failed',
              ])
          .toList(growable: false),
      footer: <String>[
        '',
        '',
        'Pass rate ${fmt.percent(ResultCalculator.passRate(results) / 100)}',
        '',
        '',
        'Average ${fmt.percent(ResultCalculator.averagePercentage(results) / 100)}',
        '',
        '',
        '',
      ],
    );
  }

  Future<ReportTable> _performance(Formatters fmt, {int? examId}) async {
    if (examId == null) return ReportTable.empty;
    final results = await _results.forExam(examId: examId);
    final grading = await _results.tableForExam(examId);
    final distribution = ResultCalculator.gradeDistribution(results, grading);
    return ReportTable(
      title: 'Academic performance',
      columns: <String>['Grade', 'Students', 'Share'],
      rows: distribution.entries
          .map((e) => <String>[
                e.key,
                fmt.number(e.value),
                fmt.percent(results.isEmpty ? 0 : e.value / results.length),
              ])
          .toList(growable: false),
      footer: <String>[
        'Total',
        fmt.number(results.length),
        fmt.percent(ResultCalculator.passRate(results) / 100),
      ],
    );
  }

  Future<ReportTable> _feeCollection(Formatters fmt, {DateTime? from, DateTime? to}) async {
    final start = from ?? DateTime(DateTime.now().year, DateTime.now().month, 1);
    final end = to ?? DateTime.now();
    final rows = await _fees.paymentsForReport(from: start, to: end);
    final total = rows.fold<double>(0, (sum, r) => sum + asDouble(r['amount']));
    return ReportTable(
      title: 'Fee collection report',
      subtitle: '${fmt.date(start)} — ${fmt.date(end)}',
      columns: <String>['Receipt', 'Date', 'Student', 'Invoice', 'Method', 'Reference', 'Amount'],
      rows: rows
          .map((r) => <String>[
                asString(r['receipt_no']),
                fmt.date(Formatters.tryParseDate(asStringOrNull(r['paid_on']))),
                asString(r['student_name']),
                asString(r['invoice_no']),
                asString(r['method']),
                asString(r['reference'], '—'),
                fmt.money(asDouble(r['amount']), withSymbol: false),
              ])
          .toList(growable: false),
      footer: <String>['', '', '', '', '', 'Total', fmt.money(total, withSymbol: false)],
      currencyColumns: <int>[6],
    );
  }

  Future<ReportTable> _outstanding(Formatters fmt) async {
    final rows = await _fees.outstandingRows();
    final total = rows.fold<double>(0, (sum, r) => sum + asDouble(r['balance']));
    return ReportTable(
      title: 'Outstanding fees',
      columns: <String>['Student ID', 'Student', 'Class', 'Section', 'Invoices', 'Balance'],
      rows: rows
          .map((r) => <String>[
                asString(r['student_uid']),
                asString(r['student_name']),
                asString(r['class_name'], '—'),
                asString(r['section_name'], '—'),
                fmt.number(asInt(r['invoices'])),
                fmt.money(asDouble(r['balance']), withSymbol: false),
              ])
          .toList(growable: false),
      footer: <String>['', '', '', '', 'Total', fmt.money(total, withSymbol: false)],
      currencyColumns: <int>[5],
    );
  }

  Future<ReportTable> _expenseReport(Formatters fmt, {DateTime? from, DateTime? to}) async {
    final start = from ?? DateTime(DateTime.now().year, DateTime.now().month, 1);
    final end = to ?? DateTime.now();
    final rows = await _expenses.reportRows(from: start, to: end);
    final total = rows.fold<double>(0, (sum, r) => sum + asDouble(r['amount']));
    return ReportTable(
      title: 'Expense report',
      subtitle: '${fmt.date(start)} — ${fmt.date(end)}',
      columns: <String>['Date', 'Title', 'Category', 'Method', 'Recorded by', 'Amount'],
      rows: rows
          .map((r) => <String>[
                fmt.date(Formatters.tryParseDate(asStringOrNull(r['expense_date']))),
                asString(r['title']),
                asString(r['category_name'], '—'),
                asString(r['payment_method']),
                asString(r['recorded_by'], '—'),
                fmt.money(asDouble(r['amount']), withSymbol: false),
              ])
          .toList(growable: false),
      footer: <String>['', '', '', '', 'Total', fmt.money(total, withSymbol: false)],
      currencyColumns: <int>[5],
    );
  }

  Future<ReportTable> _payrollReport(Formatters fmt, {String? period}) async {
    final resolved = period ?? Formatters.isoDate(DateTime.now()).substring(0, 7);
    final rows = await _payroll.reportRows(period: resolved);
    final total = rows.fold<double>(0, (sum, r) => sum + asDouble(r['net_pay']));
    return ReportTable(
      title: 'Payroll report — $resolved',
      columns: <String>['Employee ID', 'Name', 'Designation', 'Basic', 'Allowances', 'Deductions', 'Bonus', 'Net pay', 'Status'],
      rows: rows
          .map((r) => <String>[
                asString(r['employee_code']),
                asString(r['full_name']),
                asString(r['designation']),
                fmt.money(asDouble(r['basic']), withSymbol: false),
                fmt.money(asDouble(r['allowances']), withSymbol: false),
                fmt.money(asDouble(r['deductions']), withSymbol: false),
                fmt.money(asDouble(r['bonus']), withSymbol: false),
                fmt.money(asDouble(r['net_pay']), withSymbol: false),
                asString(r['status']),
              ])
          .toList(growable: false),
      footer: <String>['', '', '', '', '', '', 'Total', fmt.money(total, withSymbol: false), ''],
      currencyColumns: <int>[3, 4, 5, 6, 7],
    );
  }
}
