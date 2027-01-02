import '../../../core/theme/edora_colors.dart';
import '../../../core/utils/formatters.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/providers.dart';
import '../../../core/repositories.dart';
import '../../../core/services/export_service.dart';
import '../../../core/services/pdf/pdf_service.dart';
import '../../../shared/models/report.dart';
import '../../../shared/widgets/edora_data_grid.dart';
import '../../../shared/widgets/module_page.dart';
import '../../../shared/widgets/primitives.dart';
import '../../academics/presentation/academics_providers.dart';

/// Report centre: choose a report, a range and an export target. Every table is
/// produced by [ReportsRepository] so PDF, CSV and Excel always agree.
class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  ReportKind _kind = ReportKind.students;
  DateTime _from = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime _to = DateTime.now();
  ReportTable? _table;
  bool _busy = false;
  String? _error;

  String _label(ReportKind kind) => switch (kind) {
        ReportKind.students => context.tr('reports.students'),
        ReportKind.admissions => context.tr('reports.admissions'),
        ReportKind.attendance => context.tr('reports.attendance'),
        ReportKind.examinations => context.tr('reports.exams'),
        ReportKind.results => context.tr('reports.results'),
        ReportKind.performance => context.tr('reports.performance'),
        ReportKind.fees => context.tr('reports.fees'),
        ReportKind.outstanding => context.tr('reports.outstanding'),
        ReportKind.expenses => context.tr('reports.expenses'),
        ReportKind.payroll => context.tr('reports.payroll'),
      };

  Future<void> _run() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = ref.read(currentSessionProvider).valueOrNull;
      final table = await ref.read(reportsRepositoryProvider).build(
            _kind,
            formatters: context.fmt,
            from: _from,
            to: _to,
            sessionName: session?.name,
            period: '${_from.year}-${_from.month.toString().padLeft(2, '0')}',
          );
      if (!mounted) return;
      setState(() {
        _table = table;
        _busy = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = describeError(context, error);
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const kinds = ReportKind.values;
    return ModulePage(
      title: context.tr('reports.title'),
      subtitle: context.tr('reports.subtitle'),
      actions: <Widget>[
        EdoraSecondaryButton(
          label: context.tr('action.exportCsv'),
          icon: Icons.table_view_outlined,
          onPressed: _table == null ? null : () => _export(csv: true),
        ),
        EdoraSecondaryButton(
          label: context.tr('action.exportExcel'),
          icon: Icons.grid_on_outlined,
          onPressed: _table == null ? null : () => _export(csv: false),
        ),
        EdoraPrimaryButton(
          label: context.tr('action.exportPdf'),
          icon: Icons.picture_as_pdf_outlined,
          onPressed: _table == null ? null : _print,
        ),
      ],
      toolbar: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          ToolbarField(
            width: 210,
            child: DropdownButtonFormField<ReportKind>(
              initialValue: _kind,
              isExpanded: true,
              decoration: InputDecoration(labelText: context.tr('reports.title'), isDense: true),
              items: <DropdownMenuItem<ReportKind>>[
                for (final kind in kinds) DropdownMenuItem(value: kind, child: Text(_label(kind), overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (value) => setState(() => _kind = value ?? ReportKind.students),
            ),
          ),
          OutlinedButton.icon(
            onPressed: () async {
              final range = await showDateRangePicker(
                context: context,
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
                initialDateRange: DateTimeRange(start: _from, end: _to),
              );
              if (range != null) {
                setState(() {
                  _from = range.start;
                  _to = range.end;
                });
              }
            },
            icon: const Icon(Icons.date_range_outlined, size: 16),
            label: Text('${context.fmt.date(_from)} — ${context.fmt.date(_to)}'),
          ),
          EdoraPrimaryButton(
            label: context.tr('reports.run'),
            icon: Icons.play_arrow,
            busy: _busy,
            onPressed: _run,
          ),
        ],
      ),
      child: _error != null
          ? ErrorState(message: _error!, onRetry: _run)
          : _table == null
              ? EmptyState(
                  title: context.tr('reports.selectRange'),
                  message: context.tr('reports.subtitle'),
                  icon: Icons.bar_chart_outlined,
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(child: Text(_table!.title, style: Theme.of(context).textTheme.titleSmall)),
                        Text(
                          context.tr('reports.rows', <Object?>[context.fmt.number(_table!.rowCount)]),
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: context.tokens.mutedText),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: _table!.isEmpty
                          ? EmptyState(title: context.tr('reports.empty'), icon: Icons.inbox_outlined)
                          : EdoraDataGrid<List<String>>(
                              rows: _table!.rows,
                              dense: true,
                              columns: <GridColumn<List<String>>>[
                                for (var i = 0; i < _table!.columns.length; i++)
                                  GridColumn<List<String>>(
                                    label: _table!.columns[i],
                                    flex: 2,
                                    value: (row) => i < row.length ? row[i] : '',
                                    numeric: _table!.currencyColumns.contains(i),
                                  ),
                              ],
                            ),
                    ),
                  ],
                ),
    );
  }

  Future<void> _export({required bool csv}) async {
    final table = _table;
    if (table == null) return;
    try {
      final name = '${table.title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')}-${DateTime.now().millisecondsSinceEpoch}';
      final bytes = csv ? ExportService.toCsv(table) : ExportService.spreadsheetBytes(table, sheetName: table.title);
      final path = await ExportService.saveBytes(
        bytes: bytes is String ? bytes.codeUnits : bytes as List<int>,
        suggestedName: '$name.${csv ? 'csv' : 'xls'}',
        fallbackDirectory: '${Directory.current.path}${Platform.pathSeparator}exports',
        extensions: <String>[csv ? 'csv' : 'xls'],
      );
      if (mounted) showToast(context, path);
    } on Object catch (error) {
      if (mounted) showToast(context, describeError(context, error), error: true);
    }
  }

  Future<void> _print() async {
    final table = _table;
    if (table == null) return;
    try {
      final service = PdfService(ref.read(settingsProvider));
      final bytes = await service.report(table);
      await service.printDocument(bytes: bytes, name: table.title);
    } on Object catch (error) {
      if (mounted) showToast(context, describeError(context, error), error: true);
    }
  }
}
