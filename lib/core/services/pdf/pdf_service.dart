import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../shared/models/examination.dart';
import '../../../shared/models/finance.dart';
import '../../../shared/models/people.dart';
import '../../../shared/models/report.dart';
import '../../../shared/models/system.dart';
import '../../../shared/models/map_utils.dart';
import '../settings_service.dart';
import 'pdf_builder.dart';

/// Builds PDF bytes and hands them to the platform print dialog.
class PdfService {
  PdfService(this.settings);

  final AppSettings settings;

  Future<PdfBuilder> _builder() async => PdfBuilder(settings: settings, fonts: await PdfFonts.load());

  Future<Uint8List> reportCard({
    required StudentResult result,
    required Examination exam,
    required String sessionName,
    String? classTeacher,
  }) async {
    final builder = await _builder();
    return builder.singlePage(
      (context) => builder.reportCard(
        result: result,
        exam: exam,
        sessionName: sessionName,
        classTeacher: classTeacher,
      ),
    );
  }

  Future<Uint8List> reportCards({
    required List<StudentResult> results,
    required Examination exam,
    required String sessionName,
  }) async {
    final builder = await _builder();
    return builder.multiPage(<pw.Widget>[
      for (final result in results)
        builder.reportCard(result: result, exam: exam, sessionName: sessionName),
    ]);
  }

  Future<Uint8List> invoice({required FeeInvoice invoice, required String sessionName}) async {
    final builder = await _builder();
    return builder.singlePage((context) => builder.invoice(invoice: invoice, sessionName: sessionName));
  }

  Future<Uint8List> receipt({required FeePayment payment, required FeeInvoice invoice}) async {
    final builder = await _builder();
    return builder.singlePage((context) => builder.receipt(payment: payment, invoice: invoice));
  }

  Future<Uint8List> payslip(PayrollItem item) async {
    final builder = await _builder();
    return builder.singlePage((context) => builder.payslip(item: item, schoolName: settings.displaySchoolName));
  }

  Future<Uint8List> report(ReportTable table) async {
    final builder = await _builder();
    final doc = pw.Document(theme: builder.fonts.theme);
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        theme: builder.fonts.theme,
        header: (context) => context.pageNumber == 1
            ? pw.SizedBox()
            : pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 6),
                child: pw.Text(
                  '${table.title} — ${settings.displaySchoolName}',
                  style: pw.TextStyle(fontSize: 8, color: const PdfColor.fromInt(0xFF64748B)),
                ),
              ),
        footer: (context) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            'Page ${context.pageNumber} / ${context.pagesCount}',
            style: pw.TextStyle(fontSize: 7, color: const PdfColor.fromInt(0xFF64748B)),
          ),
        ),
        build: (context) => <pw.Widget>[builder.report(table)],
      ),
    );
    return doc.save();
  }

  Future<Uint8List> timetable({
    required String sectionLabel,
    required String sessionName,
    required List<String> dayLabels,
    required List<String> periodLabels,
    required List<List<String?>> grid,
  }) async {
    final builder = await _builder();
    return builder.singlePage(
      (context) => builder.timetable(
        sectionLabel: sectionLabel,
        sessionName: sessionName,
        grid: grid,
        dayLabels: dayLabels,
        periodLabels: periodLabels,
      ),
    );
  }

  Future<Uint8List> noticePdf(Notice notice) async {
    final builder = await _builder();
    return builder.singlePage((context) => builder.notice(notice));
  }

  /// Opens the OS print dialog (Windows print, Android print service).
  Future<void> printDocument({
    required Uint8List bytes,
    required String name,
  }) async {
    await Printing.layoutPdf(onLayout: (format) async => bytes, name: name);
  }

  Future<void> shareDocument({required Uint8List bytes, required String name}) async {
    await Printing.sharePdf(bytes: bytes, filename: name);
  }

  /// Helper used by the student profile print action.
  String studentHeading(Student student) =>
      '${student.fullName} · ${student.studentUid} · ${asString(student.classLabel)}';
}
