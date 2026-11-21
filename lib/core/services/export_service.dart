import 'dart:convert';
import 'dart:io';

import 'package:csv/csv.dart';
import 'package:file_selector/file_selector.dart';
import 'package:path/path.dart' as p;

import '../../shared/models/report.dart';
import '../utils/app_exceptions.dart';

/// CSV / Excel (SpreadsheetML) writers plus a platform-aware save helper.
abstract final class ExportService {
  static String toCsv(ReportTable table) {
    final rows = <List<Object?>>[
      table.columns,
      ...table.rows,
      if (table.footer != null) table.footer!,
    ];
    return const ListToCsvConverter().convert(rows);
  }

  /// SpreadsheetML 2003 XML: opens in Excel/LibreOffice without a binary
  /// writer dependency. Numbers are typed so Excel can sum them.
  static String toSpreadsheetXml(ReportTable table, {String sheetName = 'Report'}) {
    String escape(String value) => value
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;');

    String cell(String value, {bool numeric = false, bool header = false}) {
      final type = numeric ? 'Number' : 'String';
      final style = header ? ' ss:StyleID="header"' : '';
      return '<Cell$style><Data ss:Type="$type">${escape(value)}</Data></Cell>';
    }

    final buffer = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
      ..writeln('<?mso-application progid="Excel.Sheet"?>')
      ..writeln('<Workbook xmlns="urn:schemas-microsoft-com:office:spreadsheet" '
          'xmlns:ss="urn:schemas-microsoft-com:office:spreadsheet">')
      ..writeln('<Styles><Style ss:ID="header"><Font ss:Bold="1"/></Style></Styles>')
      ..writeln('<Worksheet ss:Name="${escape(_sheetName(sheetName))}"><Table>')
      ..writeln('<Row>${table.columns.map((c) => cell(c, header: true)).join()}</Row>');
    for (final row in table.rows) {
      buffer.writeln('<Row>${_rowCells(row, table.currencyColumns, cell)}</Row>');
    }
    if (table.footer != null) {
      buffer.writeln('<Row>${_rowCells(table.footer!, table.currencyColumns, cell)}</Row>');
    }
    buffer
      ..writeln('</Table></Worksheet></Workbook>');
    return buffer.toString();
  }

  static String _rowCells(
    List<String> row,
    List<int> currencyColumns,
    String Function(String, {bool numeric, bool header}) cell,
  ) {
    final cells = <String>[];
    for (var i = 0; i < row.length; i++) {
      final value = row[i];
      final numeric = currencyColumns.contains(i) && double.tryParse(value) != null;
      cells.add(cell(value, numeric: numeric));
    }
    return cells.join();
  }

  static String _sheetName(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[\\/\?\*\[\]:]'), ' ').trim();
    return cleaned.isEmpty ? 'Report' : cleaned.substring(0, cleaned.length.clamp(0, 31));
  }

  static List<int> spreadsheetBytes(ReportTable table, {String sheetName = 'Report'}) =>
      utf8.encode(toSpreadsheetXml(table, sheetName: sheetName));

  /// Saves bytes. Desktop opens a native save dialog; Android writes into the
  /// app documents directory (SAF save dialogs are not available for all
  /// Android versions) and returns the absolute path for the user to share.
  static Future<String> saveBytes({
    required List<int> bytes,
    required String suggestedName,
    required String fallbackDirectory,
    String mimeType = 'application/octet-stream',
    List<String> extensions = const <String>[],
  }) async {
    try {
      if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
        final location = await getSaveLocation(
          suggestedName: suggestedName,
          acceptedTypeGroups: <XTypeGroup>[
            if (extensions.isNotEmpty)
              XTypeGroup(label: 'Files', extensions: extensions)
            else
              const XTypeGroup(label: 'Files'),
          ],
        );
        if (location == null) throw const BackupException('error.fileSave', detail: 'cancelled');
        final file = File(location.path);
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes, flush: true);
        return file.path;
      }
      final dir = Directory(fallbackDirectory);
      await dir.create(recursive: true);
      final file = File(p.join(dir.path, suggestedName));
      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    } on AppException {
      rethrow;
    } on Object catch (error) {
      throw BackupException('error.fileSave', detail: '$error');
    }
  }
}
