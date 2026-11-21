import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../shared/models/examination.dart';
import '../../../shared/models/finance.dart';
import '../../../shared/models/people.dart';
import '../../../shared/models/report.dart';
import '../../../shared/models/system.dart';
import '../../utils/formatters.dart';
import '../settings_service.dart';

/// Fonts bundled with the app, embedded into every PDF so documents render on
/// any machine and in Bangla without a system font.
class PdfFonts {
  const PdfFonts({required this.base, required this.bold, required this.bangla});

  final pw.Font base;
  final pw.Font bold;
  final pw.Font bangla;

  static Future<PdfFonts> load() async {
    final base = pw.Font.ttf(await rootBundle.load('assets/fonts/Niramit-Regular.ttf'));
    final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/Inter[opsz,wght].ttf'));
    final bangla = pw.Font.ttf(await rootBundle.load('assets/fonts/HindSiliguri-Regular.ttf'));
    return PdfFonts(base: base, bold: bold, bangla: bangla);
  }

  pw.ThemeData get theme => pw.ThemeData.withFont(base: base, bold: bold, fontFallback: <pw.Font>[bangla]);
}

/// Generates the A4 artefacts approved in the design: report cards, invoices,
/// receipts, payslips, timetables and tabular reports.
class PdfBuilder {
  PdfBuilder({required this.settings, required this.fonts});

  final AppSettings settings;
  final PdfFonts fonts;

  Formatters get fmt => settings.formatters;

  static const _ink = PdfColor.fromInt(0xFF334155);
  static const _navy = PdfColor.fromInt(0xFF0F2858);
  static const _teal = PdfColor.fromInt(0xFF14B8A6);
  static const _line = PdfColor.fromInt(0xFFE2E8F0);
  static const _muted = PdfColor.fromInt(0xFF64748B);

  pw.Widget _schoolHeader(String title, {String? subtitle, String? badge}) {
    final schoolName = settings.displaySchoolName;
    final altName = settings.displaySchoolNameAlt;
    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 10),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _navy, width: 2)),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: <pw.Widget>[
          pw.Container(
            width: 44,
            height: 44,
            decoration: const pw.BoxDecoration(color: _navy, borderRadius: pw.BorderRadius.all(pw.Radius.circular(8))),
            alignment: pw.Alignment.center,
            child: pw.Text('E', style: pw.TextStyle(font: fonts.bold, fontSize: 24, color: PdfColors.white)),
          ),
          pw.SizedBox(width: 12),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: <pw.Widget>[
                pw.Text(schoolName, style: pw.TextStyle(font: fonts.bold, fontSize: 18, color: _navy)),
                if (altName.isNotEmpty)
                  pw.Text(altName, style: pw.TextStyle(font: fonts.bangla, fontSize: 10, color: _muted)),
                pw.Text(
                  <String>[
                    if (settings.schoolAddress.isNotEmpty) settings.schoolAddress,
                    if (settings.schoolPhone.isNotEmpty) 'Tel: ${settings.schoolPhone}',
                    if (settings.schoolEmail.isNotEmpty) settings.schoolEmail,
                  ].join(' · '),
                  style: pw.TextStyle(fontSize: 8, color: _muted),
                ),
              ],
            ),
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: <pw.Widget>[
              pw.Text(title, style: pw.TextStyle(font: fonts.bold, fontSize: 12, color: _navy)),
              if (subtitle != null) pw.Text(subtitle, style: pw.TextStyle(fontSize: 8.5, color: _muted)),
              if (badge != null)
                pw.Container(
                  margin: const pw.EdgeInsets.only(top: 4),
                  padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: const pw.BoxDecoration(color: _teal, borderRadius: pw.BorderRadius.all(pw.Radius.circular(4))),
                  child: pw.Text(badge, style: pw.TextStyle(fontSize: 7.5, color: PdfColors.white)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _labelValue(String label, String value) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(
          children: <pw.Widget>[
            pw.SizedBox(
              width: 78,
              child: pw.Text(label, style: pw.TextStyle(fontSize: 8.5, color: _muted)),
            ),
            pw.Expanded(child: pw.Text(value, style: pw.TextStyle(fontSize: 9, font: fonts.bold, color: _ink))),
          ],
        ),
      );

  pw.Widget _table(List<String> headers, List<List<String>> rows, {List<int> numeric = const <int>[], List<String>? footer}) {
    pw.Widget cell(String text, {bool header = false, bool alignRight = false}) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
          child: pw.Text(
            text,
            textAlign: alignRight ? pw.TextAlign.right : pw.TextAlign.left,
            style: pw.TextStyle(
              fontSize: 8,
              font: header ? fonts.bold : fonts.base,
              color: header ? PdfColors.white : _ink,
            ),
          ),
        );

    return pw.Table(
      border: pw.TableBorder.all(color: _line, width: 0.5),
      children: <pw.TableRow>[
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: _navy),
          children: <pw.Widget>[
            for (var i = 0; i < headers.length; i++) cell(headers[i], header: true, alignRight: numeric.contains(i)),
          ],
        ),
        for (final row in rows)
          pw.TableRow(
            children: <pw.Widget>[
              for (var i = 0; i < row.length; i++) cell(row[i], alignRight: numeric.contains(i)),
            ],
          ),
        if (footer != null)
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFF1F5F9)),
            children: <pw.Widget>[
              for (var i = 0; i < footer.length; i++)
                cell(footer[i], header: true, alignRight: numeric.contains(i)),
            ],
          ),
      ],
    );
  }

  pw.Widget _signatures({bool payer = false}) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 26),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: <pw.Widget>[
            _signature(payer ? 'Guardian' : 'Class teacher'),
            _signature('Principal'),
          ],
        ),
      );

  pw.Widget _signature(String role) => pw.Column(
        children: <pw.Widget>[
          pw.Container(width: 120, decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: _muted, width: 0.6)))),
          pw.SizedBox(height: 3),
          pw.Text(role, style: pw.TextStyle(fontSize: 8, color: _muted)),
        ],
      );

  /// A4 report card with subject table, totals, GPA and signatures.
  pw.Widget reportCard({
    required StudentResult result,
    required Examination exam,
    required String sessionName,
    String? classTeacher,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: <pw.Widget>[
        _schoolHeader('Report Card', subtitle: exam.name, badge: result.isPassed ? 'PASSED' : 'FAILED'),
        pw.SizedBox(height: 10),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: <pw.Widget>[
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: <pw.Widget>[
                  _labelValue('Student', result.studentName),
                  _labelValue('Student ID', result.studentUid ?? '—'),
                  _labelValue('Class', '${result.className ?? '—'} · ${result.sectionName ?? '—'}'),
                ],
              ),
            ),
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: <pw.Widget>[
                  _labelValue('Session', sessionName),
                  _labelValue('Roll', result.rollNo == null ? '—' : '${result.rollNo}'),
                  _labelValue('Position', '${result.position} / ${result.totalFull == 0 ? '—' : ''}'),
                ],
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 8),
        _table(
          <String>['Subject', 'Full marks', 'Pass marks', 'Obtained', 'Grade', 'GPA'],
          <List<String>>[
            for (final subject in result.subjects)
              <String>[
                subject.subjectName,
                fmt.number(subject.fullMark, decimals: 0),
                fmt.number(subject.passMark, decimals: 0),
                subject.isAbsent ? 'Absent' : fmt.number(subject.marks ?? 0, decimals: 0),
                subject.grade ?? '—',
                fmt.number(subject.gpa, decimals: 2),
              ],
          ],
          numeric: <int>[1, 2, 3, 5],
          footer: <String>[
            'Total',
            fmt.number(result.totalFull, decimals: 0),
            '—',
            fmt.number(result.totalMarks, decimals: 0),
            result.grade,
            fmt.number(result.gpa, decimals: 2),
          ],
        ),
        pw.SizedBox(height: 8),
        pw.Row(
          children: <pw.Widget>[
            _statBox('Percentage', fmt.percent(result.percentage / 100)),
            _statBox('GPA', fmt.number(result.gpa, decimals: 2)),
            _statBox('Failed subjects', fmt.number(result.failedSubjects)),
            _statBox('Remarks', result.remarks ?? '—', wide: true),
          ],
        ),
        _signatures(),
        pw.SizedBox(height: 6),
        pw.Text(
          'Generated by EDORA · ${fmt.dateTime(DateTime.now())}',
          style: pw.TextStyle(fontSize: 7, color: _muted),
        ),
      ],
    );
  }

  pw.Widget _statBox(String label, String value, {bool wide = false}) => pw.Expanded(
        flex: wide ? 2 : 1,
        child: pw.Container(
          margin: const pw.EdgeInsets.only(right: 6),
          padding: const pw.EdgeInsets.all(6),
          decoration: const pw.BoxDecoration(
            color: PdfColor.fromInt(0xFFF8FAFC),
            border: pw.Border.fromBorderSide(pw.BorderSide(color: _line, width: 0.5)),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: <pw.Widget>[
              pw.Text(label, style: pw.TextStyle(fontSize: 7, color: _muted)),
              pw.SizedBox(height: 2),
              pw.Text(value, style: pw.TextStyle(fontSize: 10, font: fonts.bold, color: _navy)),
            ],
          ),
        ),
      );

  pw.Widget invoice({
    required FeeInvoice invoice,
    required String sessionName,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: <pw.Widget>[
        _schoolHeader('Invoice', subtitle: invoice.invoiceNo, badge: invoice.status.toUpperCase()),
        pw.SizedBox(height: 10),
        pw.Row(
          children: <pw.Widget>[
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: <pw.Widget>[
                  _labelValue('Student', invoice.studentName ?? '—'),
                  _labelValue('Student ID', invoice.studentUid ?? '—'),
                  _labelValue('Class', '${invoice.className ?? '—'} · ${invoice.sectionName ?? '—'}'),
                ],
              ),
            ),
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: <pw.Widget>[
                  _labelValue('Session', sessionName),
                  _labelValue('Due date', fmt.date(invoice.dueDate)),
                  _labelValue('Period', invoice.periodLabel ?? '—'),
                ],
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 10),
        _table(
          <String>['Description', 'Amount'],
          <List<String>>[
            <String>[invoice.title, fmt.money(invoice.amount, withSymbol: false)],
            if (invoice.discount > 0) <String>['Discount', '-${fmt.money(invoice.discount, withSymbol: false)}'],
            if (invoice.fine > 0) <String>['Fine', fmt.money(invoice.fine, withSymbol: false)],
          ],
          numeric: <int>[1],
          footer: <String>[
            'Total payable ${fmt.currencySymbol}',
            fmt.money(invoice.payable, withSymbol: false),
          ],
        ),
        pw.SizedBox(height: 8),
        pw.Row(
          children: <pw.Widget>[
            _statBox('Paid', fmt.money(invoice.paidAmount)),
            _statBox('Balance', fmt.money(invoice.balance)),
            _statBox('Status', invoice.status),
          ],
        ),
        _signatures(payer: true),
      ],
    );
  }

  pw.Widget receipt({required FeePayment payment, required FeeInvoice invoice}) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: <pw.Widget>[
        _schoolHeader('Money Receipt', subtitle: payment.receiptNo, badge: 'PAID'),
        pw.SizedBox(height: 10),
        pw.Row(
          children: <pw.Widget>[
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: <pw.Widget>[
                  _labelValue('Student', payment.studentName ?? invoice.studentName ?? '—'),
                  _labelValue('Invoice', payment.invoiceNo ?? invoice.invoiceNo),
                  _labelValue('Method', payment.method),
                ],
              ),
            ),
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: <pw.Widget>[
                  _labelValue('Date', fmt.date(payment.paidOn)),
                  _labelValue('Received by', payment.receivedBy ?? '—'),
                  _labelValue('Reference', payment.reference ?? '—'),
                ],
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 12),
        pw.Container(
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            color: const PdfColor.fromInt(0xFFF0FDFA),
            border: pw.Border.all(color: _teal, width: 0.8),
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: <pw.Widget>[
              pw.Text('Amount received', style: pw.TextStyle(fontSize: 10, color: _ink)),
              pw.Text(fmt.money(payment.amount), style: pw.TextStyle(fontSize: 14, font: fonts.bold, color: _navy)),
            ],
          ),
        ),
        pw.SizedBox(height: 8),
        _table(
          <String>['Invoice', 'Total payable', 'Paid to date', 'Balance'],
          <List<String>>[
            <String>[
              invoice.invoiceNo,
              fmt.money(invoice.payable, withSymbol: false),
              fmt.money(invoice.paidAmount, withSymbol: false),
              fmt.money(invoice.balance, withSymbol: false),
            ],
          ],
          numeric: <int>[1, 2, 3],
        ),
        _signatures(payer: true),
      ],
    );
  }

  pw.Widget payslip({required PayrollItem item, required String schoolName}) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: <pw.Widget>[
        _schoolHeader('Payslip', subtitle: item.period, badge: (item.status).toUpperCase()),
        pw.SizedBox(height: 10),
        pw.Row(
          children: <pw.Widget>[
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: <pw.Widget>[
                  _labelValue('Employee', item.employeeName ?? '—'),
                  _labelValue('Designation', item.designation ?? '—'),
                ],
              ),
            ),
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: <pw.Widget>[
                  _labelValue('Period', item.period ?? '—'),
                  _labelValue('Status', item.status),
                ],
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 10),
        _table(
          <String>['Component', 'Amount'],
          <List<String>>[
            <String>['Basic salary', fmt.money(item.basic, withSymbol: false)],
            <String>['Allowances', fmt.money(item.allowances, withSymbol: false)],
            <String>['Bonus', fmt.money(item.bonus, withSymbol: false)],
            <String>['Deductions', '-${fmt.money(item.deductions, withSymbol: false)}'],
          ],
          numeric: <int>[1],
          footer: <String>['Net pay', fmt.money(item.netPay, withSymbol: false)],
        ),
        _signatures(),
      ],
    );
  }

  pw.Widget report(ReportTable table) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: <pw.Widget>[
        _schoolHeader(table.title, subtitle: table.subtitle ?? settings.displaySchoolName),
        pw.SizedBox(height: 10),
        _table(table.columns, table.rows, numeric: table.currencyColumns, footer: table.footer),
        pw.SizedBox(height: 10),
        pw.Text(
          '${table.rowCount} rows · generated ${fmt.dateTime(DateTime.now())}',
          style: pw.TextStyle(fontSize: 7, color: _muted),
        ),
      ],
    );
  }

  pw.Widget timetable({
    required String sectionLabel,
    required String sessionName,
    required List<List<String?>> grid,
    required List<String> dayLabels,
    required List<String> periodLabels,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: <pw.Widget>[
        _schoolHeader('Class Routine', subtitle: '$sectionLabel · $sessionName'),
        pw.SizedBox(height: 10),
        _table(
          <String>['Period', ...dayLabels],
          <List<String>>[
            for (var p = 0; p < periodLabels.length; p++)
              <String>[periodLabels[p], for (var d = 0; d < dayLabels.length; d++) grid[p][d] ?? '—'],
          ],
        ),
        pw.SizedBox(height: 20),
        pw.Text('Prepared by EDORA', style: pw.TextStyle(fontSize: 7, color: _muted)),
      ],
    );
  }

  pw.Widget notice(Notice notice) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: <pw.Widget>[
        _schoolHeader('Notice', subtitle: notice.category, badge: notice.audience.toUpperCase()),
        pw.SizedBox(height: 12),
        pw.Text(notice.title, style: pw.TextStyle(fontSize: 15, font: fonts.bold, color: _navy)),
        pw.SizedBox(height: 4),
        pw.Text('Published ${fmt.date(notice.publishDate)}', style: pw.TextStyle(fontSize: 8, color: _muted)),
        pw.SizedBox(height: 10),
        pw.Text(notice.body, style: pw.TextStyle(fontSize: 10, font: fonts.bangla, lineSpacing: 3)),
        _signatures(),
      ],
    );
  }

  /// Wraps any widget into a single A4 page document.
  Future<Uint8List> singlePage(pw.Widget Function(pw.Context context) build) async {
    final doc = pw.Document(theme: fonts.theme);
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        theme: fonts.theme,
        build: build,
      ),
    );
    return doc.save();
  }

  /// Multi-page (for bulk report cards) with one student per page.
  Future<Uint8List> multiPage(List<pw.Widget> pages) async {
    final doc = pw.Document(theme: fonts.theme);
    for (final page in pages) {
      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(24),
          theme: fonts.theme,
          build: (context) => <pw.Widget>[page],
        ),
      );
    }
    return doc.save();
  }

  /// Kept for API symmetry with the design's A4 artefacts.
  static const PdfPageFormat a4 = PdfPageFormat.a4;

  /// Placeholder used when a document needs the student photograph.
  pw.Widget photoOrPlaceholder(String? path, String initials) => pw.Container(
        width: 60,
        height: 70,
        decoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFF1F5F9)),
        alignment: pw.Alignment.center,
        child: pw.Text(initials, style: pw.TextStyle(font: fonts.bold, fontSize: 18, color: _navy)),
      );
}

/// Used by callers that want a student summary line without importing models.
String studentLine(Student student) => '${student.fullName} (${student.studentUid})';
