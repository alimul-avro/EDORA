import '../../../core/utils/formatters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/providers.dart';
import '../../../core/repositories.dart';
import '../../../core/security/permissions.dart';
import '../../../core/utils/app_exceptions.dart';
import '../../../shared/models/academic.dart';
import '../../../shared/models/examination.dart';
import '../../../shared/widgets/edora_data_grid.dart';
import '../../../shared/widgets/edora_form_dialog.dart';
import '../../../shared/widgets/module_page.dart';
import '../../../shared/widgets/primitives.dart';
import '../../academics/presentation/academics_providers.dart';
import '../../authentication/presentation/auth_providers.dart';

class ExaminationsScreen extends ConsumerStatefulWidget {
  const ExaminationsScreen({super.key});

  @override
  ConsumerState<ExaminationsScreen> createState() => _ExaminationsScreenState();
}

class _ExaminationsScreenState extends ConsumerState<ExaminationsScreen> {
  late Future<List<Examination>> _future = _load();

  Future<List<Examination>> _load() async {
    final session = await ref.read(currentSessionProvider.future);
    return ref.read(examinationsRepositoryProvider).list(sessionId: session?.id);
  }

  void _reload() => setState(() {
        _future = _load();
      });

  @override
  Widget build(BuildContext context) {
    ref.listen(dataRevisionProvider, (_, __) => _reload());
    final actor = ref.watch(authControllerProvider);
    final canManage = actor?.can(Perm.examsManage) ?? false;
    return ModulePage(
      title: context.tr('exams.title'),
      subtitle: context.tr('exams.subtitle'),
      actions: <Widget>[
        if (canManage)
          EdoraPrimaryButton(
            label: context.tr('exams.new'),
            icon: Icons.add_task_outlined,
            onPressed: () => _createExam(actor),
          ),
      ],
      child: FutureBuilder<List<Examination>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.isFirstLoad) return const LoadingState();
          if (snapshot.hasError) {
            return ErrorState(message: describeError(context, snapshot.error!), onRetry: _reload);
          }
          final exams = snapshot.data ?? const <Examination>[];
          if (exams.isEmpty) {
            return EmptyState(title: context.tr('exams.empty'), icon: Icons.assignment_outlined);
          }
          return EdoraDataGrid<Examination>(
            rows: exams,
            actionsWidth: 148,
            rowActions: (exam) => <Widget>[
              IconButton(
                icon: const Icon(Icons.list_alt_outlined, size: 17),
                tooltip: context.tr('exams.schedule'),
                onPressed: () => _scheduleDialog(actor, exam),
              ),
              IconButton(
                icon: const Icon(Icons.edit_note_outlined, size: 17),
                tooltip: context.tr('exams.marksEntry'),
                onPressed: () => context.go('/examinations/${exam.id}/marks'),
              ),
              if (actor?.can(Perm.resultsPublish) ?? false)
                IconButton(
                  icon: Icon(
                    exam.isPublished ? Icons.verified_outlined : Icons.publish_outlined,
                    size: 17,
                  ),
                  tooltip: context.tr('exams.publishResults'),
                  onPressed: () async {
                    await ref.read(examinationsRepositoryProvider).setStatus(
                          actor!,
                          exam.id,
                          exam.isPublished ? 'ongoing' : 'published',
                        );
                    _reload();
                    bumpDataFrom(ref);
                  },
                ),
            ],
            columns: <GridColumn<Examination>>[
              GridColumn<Examination>(
                label: context.tr('label.exam'),
                flex: 3,
                value: (e) => e.name,
                sortValue: (e) => e.name,
              ),
              GridColumn<Examination>(label: context.tr('label.examType'), width: 130, value: (e) => e.examTypeName ?? '—'),
              GridColumn<Examination>(label: context.tr('label.class'), width: 120, value: (e) => e.className ?? context.tr('label.all')),
              GridColumn<Examination>(
                label: context.tr('label.date'),
                width: 120,
                value: (e) => context.fmt.date(e.startDate),
                sortValue: (e) => e.startDate ?? DateTime(2000),
              ),
              GridColumn<Examination>(
                label: context.tr('exams.marksEntry'),
                width: 110,
                numeric: true,
                value: (e) => '${context.fmt.number(e.subjectCount)} / ${context.fmt.number(e.resultCount)}',
              ),
              GridColumn<Examination>(
                label: context.tr('label.status'),
                width: 110,
                value: (e) => context.tr('status.${e.status}'),
                cell: (e) => StatusBadge(status: e.status, dense: true),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _createExam(AuthContext? actor) async {
    if (actor == null) return;
    final session = await ref.read(currentSessionProvider.future);
    if (session == null) {
      if (mounted) showToast(context, context.tr('error.sessionRequired'), error: true);
      return;
    }
    final types = ref.read(examTypesProvider).valueOrNull ?? const <ExamType>[];
    final classes = ref.read(classOptionsProvider).valueOrNull ?? const <LookupOption>[];
    final grading = ref.read(gradingSystemsProvider).valueOrNull ?? const <GradingSystem>[];
    if (!mounted) return;
    final saved = await showEdoraForm(
      context,
      title: context.tr('exams.new'),
      fields: <FormFieldSpec>[
        FormFieldSpec(key: 'name', label: context.tr('label.exam'), type: FieldType.text, required: true),
        FormFieldSpec(
          key: 'type',
          label: context.tr('label.examType'),
          type: FieldType.dropdown,
          options: <FormOption>[for (final type in types) FormOption(value: type.id, label: type.name)],
        ),
        FormFieldSpec(
          key: 'class_id',
          label: context.tr('label.class'),
          type: FieldType.dropdown,
          options: <FormOption>[for (final c in classes) FormOption(value: c.id, label: c.label)],
        ),
        FormFieldSpec(
          key: 'grading',
          label: context.tr('label.gradingSystem'),
          type: FieldType.dropdown,
          options: <FormOption>[for (final g in grading) FormOption(value: g.id, label: g.name)],
        ),
        FormFieldSpec(key: 'start', label: context.tr('label.from'), type: FieldType.date, initialValue: DateTime.now()),
        FormFieldSpec(key: 'end', label: context.tr('label.to'), type: FieldType.date, initialValue: DateTime.now().add(const Duration(days: 7))),
        FormFieldSpec(key: 'instructions', label: context.tr('exams.instructions'), type: FieldType.multiline, fullWidth: true),
      ],
      onSubmit: (values) async {
        try {
          await ref.read(examinationsRepositoryProvider).create(
                actor,
                name: values['name'] as String? ?? '',
                sessionId: session.id,
                examTypeId: values['type'] as int?,
                classId: values['class_id'] as int?,
                startDate: values['start'] as DateTime?,
                endDate: values['end'] as DateTime?,
                gradingSystemId: values['grading'] as int?,
                instructions: values['instructions'] as String?,
              );
          return null;
        } on AppException catch (error) {
          return error.messageKey;
        }
      },
    );
    if (saved) {
      _reload();
      bumpDataFrom(ref);
    }
  }

  Future<void> _scheduleDialog(AuthContext? actor, Examination exam) async {
    final subjects = ref.read(subjectsProvider).valueOrNull ?? const <Subject>[];
    final schedules = await ref.read(examinationsRepositoryProvider).schedules(exam.id);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${context.tr('exams.schedule')} — ${exam.name}'),
        content: SizedBox(
          width: 560,
          height: 380,
          child: Column(
            children: <Widget>[
              if (actor?.can(Perm.examsManage) ?? false)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () async {
                      Navigator.pop(dialogContext);
                      await _addSchedule(actor!, exam, subjects);
                    },
                    icon: const Icon(Icons.add, size: 16),
                    label: Text(context.tr('exams.newSchedule')),
                  ),
                ),
              Expanded(
                child: schedules.isEmpty
                    ? Center(child: Text(context.tr('exams.noSchedule')))
                    : SingleChildScrollView(
                        child: DataTable(
                          columns: <DataColumn>[
                            DataColumn(label: Text(context.tr('label.subject'))),
                            DataColumn(label: Text(context.tr('label.date'))),
                            DataColumn(label: Text(context.tr('exams.fullMark')), numeric: true),
                            DataColumn(label: Text(context.tr('exams.passMark')), numeric: true),
                          ],
                          rows: <DataRow>[
                            for (final schedule in schedules)
                              DataRow(cells: <DataCell>[
                                DataCell(Text(schedule.subjectName)),
                                DataCell(Text(context.fmt.date(schedule.examDate))),
                                DataCell(Text(context.fmt.number(schedule.fullMark, decimals: 0))),
                                DataCell(Text(context.fmt.number(schedule.passMark, decimals: 0))),
                              ]),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(dialogContext.tr('action.close'))),
        ],
      ),
    );
  }

  Future<void> _addSchedule(AuthContext actor, Examination exam, List<Subject> subjects) async {
    final saved = await showEdoraForm(
      context,
      title: context.tr('exams.newSchedule'),
      fields: <FormFieldSpec>[
        FormFieldSpec(
          key: 'subject',
          label: context.tr('label.subject'),
          type: FieldType.dropdown,
          required: true,
          options: <FormOption>[for (final subject in subjects) FormOption(value: subject.id, label: subject.name)],
        ),
        FormFieldSpec(key: 'date', label: context.tr('label.examDate'), type: FieldType.date, initialValue: DateTime.now()),
        FormFieldSpec(key: 'full', label: context.tr('label.fullMark'), type: FieldType.number, initialValue: 100),
        FormFieldSpec(key: 'pass', label: context.tr('label.passMark'), type: FieldType.number, initialValue: 33),
        FormFieldSpec(key: 'room', label: context.tr('label.room'), type: FieldType.text),
      ],
      onSubmit: (values) async {
        final subjectId = values['subject'] as int?;
        if (subjectId == null) return 'validation.required';
        try {
          await ref.read(examinationsRepositoryProvider).addSchedule(
                actor,
                examId: exam.id,
                subjectId: subjectId,
                classId: exam.classId,
                examDate: values['date'] as DateTime?,
                fullMark: (values['full'] as double?) ?? 100,
                passMark: (values['pass'] as double?) ?? 33,
                room: values['room'] as String?,
              );
          return null;
        } on AppException catch (error) {
          return error.messageKey;
        }
      },
    );
    if (saved) _reload();
  }
}
