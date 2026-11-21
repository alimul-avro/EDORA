import 'package:flutter/foundation.dart';

/// A formatted tabular report, printable to PDF or exported to CSV/Excel.
@immutable
class ReportTable {
  const ReportTable({
    required this.title,
    required this.columns,
    required this.rows,
    this.footer,
    this.currencyColumns = const <int>[],
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final List<String> columns;
  final List<List<String>> rows;
  final List<String>? footer;

  /// Indices of columns holding money, used for right alignment and totals.
  final List<int> currencyColumns;

  bool get isEmpty => rows.isEmpty;

  int get rowCount => rows.length;

  static const empty = ReportTable(title: '', columns: <String>[], rows: <List<String>>[]);
}

/// Report identifiers used by the report centre.
enum ReportKind {
  students,
  admissions,
  attendance,
  examinations,
  results,
  fees,
  outstanding,
  expenses,
  payroll,
  performance,
}
