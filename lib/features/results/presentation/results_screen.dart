import '../../../core/utils/formatters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/providers.dart';
import '../../../core/repositories.dart';
import '../../../core/services/pdf/pdf_service.dart';
import '../../../core/theme/edora_colors.dart';
import '../../../shared/models/academic.dart';
import '../../../shared/models/examination.dart';
import '../../../shared/widgets/edora_data_grid.dart';
import '../../../shared/widgets/module_page.dart';
import '../../../shared/widgets/primitives.dart';
import '../../academics/presentation/academics_providers.dart';
import '../../examinations/domain/grading.dart';
import '../domain/result_calculator.dart';

final examsForResultsProvider = FutureProvider.autoDispose<List<Examination>>((ref) async {
  ref.watch(dataRevisionProvider);
  final session = await ref.watch(currentSessionProvider.future);
  return ref.read(examinationsRepositoryProvider).list(sessionId: session?.id);
});

class ResultsScreen extends ConsumerStatefulWidget {
  const ResultsScreen({super.key});

  @override
  ConsumerState<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends ConsumerState<ResultsScreen> {
  int? _examId;
  int? _sectionId;
  Future<List<StudentResult>>? _future;
  GradingTable _grading = GradingTable.fallback();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _openLatest());
  }

  /// Shows the newest examination that has marks right away instead of an empty page.
  Future<void> _openLatest() async {
    final exams = await ref.read(examsForResultsProvider.future);
    if (!mounted || _examId != null) return;
    final exam = exams.where((e) => e.resultCount > 0).firstOrNull ?? exams.firstOrNull;
    if (exam == null) return;
    _examId = exam.id;
    await _compute();
  }

  Future<void> _compute() async {
    final examId = _examId;
    if (examId == null) return;
    setState(() {
      _future = ref.read(resultsRepositoryProvider).forExam(examId: examId, sectionId: _sectionId);
    });
    _grading = await ref.read(resultsRepositoryProvider).tableForExam(examId);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(dataRevisionProvider, (_, __) => _compute());
    final exams = ref.watch(examsForResultsProvider).valueOrNull ?? const <Examination>[];
    final sections = ref.watch(sectionOptionsProvider).valueOrNull ?? const <LookupOption>[];
    final session = ref.watch(currentSessionProvider).valueOrNull;

    return ModulePage(
      title: context.tr('results.title'),
      subtitle: context.tr('results.subtitle'),
      actions: <Widget>[
        EdoraSecondaryButton(
          label: context.tr('results.printAll'),
          icon: Icons.print_outlined,
          onPressed: _printAll,
        ),
      ],
      toolbar: Wrap(
        spacing: 10,
        runSpacing: 8,
        children: <Widget>[
          ToolbarField(
            width: 240,
            child: DropdownButtonFormField<int>(
              initialValue: _examId,
              isExpanded: true,
              decoration: InputDecoration(labelText: context.tr('results.selectExam'), isDense: true),
              items: <DropdownMenuItem<int>>[
                for (final exam in exams)
                  DropdownMenuItem(value: exam.id, child: Text(exam.name, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (value) {
                _examId = value;
                _compute();
              },
            ),
          ),
          ToolbarField(
            width: 210,
            share: 0.5,
            child: DropdownButtonFormField<int?>(
              initialValue: _sectionId,
              isExpanded: true,
              decoration: InputDecoration(labelText: context.tr('results.selectSection'), isDense: true),
              items: <DropdownMenuItem<int?>>[
                DropdownMenuItem<int?>(value: null, child: Text(context.tr('label.all'))),
                for (final section in sections)
                  DropdownMenuItem<int?>(value: section.id, child: Text(section.label, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (value) {
                _sectionId = value;
                _compute();
              },
            ),
          ),
          EdoraPrimaryButton(
            label: context.tr('results.generate'),
            icon: Icons.calculate_outlined,
            onPressed: _examId == null ? null : _compute,
          ),
        ],
      ),
      child: _future == null
          ? EmptyState(
              title: context.tr('results.selectExam'),
              message: session?.name,
              icon: Icons.workspace_premium_outlined,
            )
          : FutureBuilder<List<StudentResult>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.isFirstLoad) return const LoadingState();
                if (snapshot.hasError) {
                  return ErrorState(message: describeError(context, snapshot.error!), onRetry: _compute);
                }
                final results = snapshot.data ?? const <StudentResult>[];
                if (results.isEmpty) {
                  return EmptyState(title: context.tr('results.noResults'), icon: Icons.table_chart_outlined);
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    MetricStrip(
                      children: <Widget>[
                        MetricCard(
                          label: context.tr('results.passRate'),
                          value: context.fmt.percent(ResultCalculator.passRate(results) / 100),
                          icon: Icons.verified_outlined,
                          accent: EdoraColors.success,
                          compact: true,
                        ),
                        MetricCard(
                          label: context.tr('label.percentage'),
                          value: context.fmt.percent(ResultCalculator.averagePercentage(results) / 100),
                          icon: Icons.percent,
                          compact: true,
                        ),
                        for (final entry in ResultCalculator.gradeDistribution(results, _grading).entries.take(5))
                          MetricCard(
                            label: entry.key,
                            value: context.fmt.number(entry.value),
                            compact: true,
                            accent: EdoraColors.information,
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: EdoraDataGrid<StudentResult>(
                        rows: results,
                        cardTitle: 2,
                        rowActions: (result) => <Widget>[
                          IconButton(
                            tooltip: context.tr('results.reportCard'),
                            icon: const Icon(Icons.picture_as_pdf_outlined, size: 17),
                            onPressed: () => _printOne(result),
                          ),
                        ],
                        columns: <GridColumn<StudentResult>>[
                          GridColumn<StudentResult>(
                            label: context.tr('label.position'),
                            width: 78,
                            numeric: true,
                            value: (r) => context.fmt.number(r.position),
                            sortValue: (r) => r.position,
                          ),
                          GridColumn<StudentResult>(
                            label: context.tr('label.roll'),
                            width: 66,
                            value: (r) => r.rollNo == null ? '—' : context.fmt.number(r.rollNo!),
                          ),
                          GridColumn<StudentResult>(
                            label: context.tr('label.student'),
                            flex: 3,
                            value: (r) => r.studentName,
                            sortValue: (r) => r.studentName,
                            cell: (r) => Row(
                              children: <Widget>[
                                InitialsAvatar(name: r.studentName, size: 26),
                                const SizedBox(width: 8),
                                Expanded(child: Text(r.studentName, overflow: TextOverflow.ellipsis)),
                              ],
                            ),
                          ),
                          GridColumn<StudentResult>(
                            label: context.tr('results.totalMarks'),
                            width: 112,
                            numeric: true,
                            value: (r) =>
                                '${context.fmt.number(r.totalMarks, decimals: 0)} / ${context.fmt.number(r.totalFull, decimals: 0)}',
                            sortValue: (r) => r.totalMarks,
                          ),
                          GridColumn<StudentResult>(
                            label: context.tr('label.percentage'),
                            width: 100,
                            numeric: true,
                            value: (r) => context.fmt.percent(r.percentage / 100),
                            sortValue: (r) => r.percentage,
                          ),
                          GridColumn<StudentResult>(
                            label: context.tr('label.gpa'),
                            width: 76,
                            numeric: true,
                            value: (r) => context.fmt.number(r.gpa, decimals: 2),
                            sortValue: (r) => r.gpa,
                          ),
                          GridColumn<StudentResult>(
                            label: context.tr('label.grade'),
                            width: 84,
                            value: (r) => r.grade,
                            cell: (r) => StatusBadge(
                              status: r.isPassed ? 'present' : 'absent',
                              label: r.grade,
                              dense: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }

  Future<Examination?> _selectedExam() async {
    final examId = _examId;
    if (examId == null) return null;
    final exams = await ref.read(examsForResultsProvider.future);
    for (final exam in exams) {
      if (exam.id == examId) return exam;
    }
    return null;
  }

  Future<void> _printOne(StudentResult result) async {
    final exam = await _selectedExam();
    if (exam == null || !mounted) return;
    final service = PdfService(ref.read(settingsProvider));
    final sessionName = ref.read(currentSessionProvider).valueOrNull?.name ?? '';
    try {
      final bytes = await service.reportCard(result: result, exam: exam, sessionName: sessionName);
      await service.printDocument(bytes: bytes, name: 'report-card-${result.studentId}');
    } on Object catch (error) {
      if (mounted) showToast(context, describeError(context, error), error: true);
    }
  }

  Future<void> _printAll() async {
    final exam = await _selectedExam();
    final future = _future;
    if (exam == null || future == null || !mounted) return;
    final results = await future;
    if (results.isEmpty) return;
    final service = PdfService(ref.read(settingsProvider));
    final sessionName = ref.read(currentSessionProvider).valueOrNull?.name ?? '';
    try {
      final bytes = await service.reportCards(results: results, exam: exam, sessionName: sessionName);
      await service.printDocument(bytes: bytes, name: 'report-cards-${exam.name}');
    } on Object catch (error) {
      if (mounted) showToast(context, describeError(context, error), error: true);
    }
  }
}
