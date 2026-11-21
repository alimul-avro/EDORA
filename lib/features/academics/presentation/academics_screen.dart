import '../../../core/utils/formatters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/providers.dart';
import '../../../core/security/permissions.dart';
import '../../../core/theme/edora_colors.dart';
import '../../../core/utils/app_exceptions.dart';
import '../../../shared/models/academic.dart';
import '../../../shared/models/examination.dart';
import '../../../shared/widgets/edora_data_grid.dart';
import '../../../shared/widgets/edora_form_dialog.dart';
import '../../../shared/widgets/module_page.dart';
import '../../../shared/widgets/primitives.dart';
import '../../authentication/presentation/auth_providers.dart';
import 'academics_providers.dart';

class AcademicsScreen extends ConsumerWidget {
  const AcademicsScreen({super.key, this.sessionId});

  final int? sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actor = ref.watch(authControllerProvider);
    final canManage = actor?.can(Perm.academicsManage) ?? false;
    return DefaultTabController(
      length: 4,
      child: ModulePage(
        title: context.tr('academics.title'),
        subtitle: context.tr('academics.subtitle'),
        actions: <Widget>[
          if (canManage) ...<Widget>[
            EdoraSecondaryButton(
              label: context.tr('academics.newClass'),
              icon: Icons.add,
              onPressed: () => addClassDialog(context, ref),
            ),
            EdoraSecondaryButton(
              label: context.tr('academics.newSubject'),
              icon: Icons.menu_book_outlined,
              onPressed: () => _newSubject(context, ref, actor),
            ),
            EdoraSecondaryButton(
              label: context.tr('academics.newGrading'),
              icon: Icons.grading_outlined,
              onPressed: () => _newGrading(context, ref, actor),
            ),
            EdoraPrimaryButton(
              label: context.tr('academics.promote'),
              icon: Icons.upgrade_outlined,
              onPressed: () => _promote(context, ref, actor),
            ),
          ],
        ],
        toolbar: TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: <Widget>[
            Tab(text: context.tr('academics.sessions')),
            Tab(text: context.tr('academics.classes')),
            Tab(text: context.tr('academics.subjects')),
            Tab(text: context.tr('academics.gradingSystems')),
          ],
        ),
        child: TabBarView(
          children: <Widget>[
            _SessionsTab(canManage: canManage),
            _ClassesTab(canManage: canManage),
            _SubjectsTab(canManage: canManage),
            _GradingTab(canManage: canManage),
          ],
        ),
      ),
    );
  }
}

class _SessionsTab extends ConsumerWidget {
  const _SessionsTab({required this.canManage});

  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(sessionsProvider);
    return AsyncContent<List<AcademicSession>>(
      value: sessions,
      isEmpty: (rows) => rows.isEmpty,
      emptyTitle: context.tr('dash.noSession'),
      emptyIcon: Icons.event_note_outlined,
      onRetry: () => ref.invalidate(sessionsProvider),
      builder: (rows) => EdoraDataGrid<AcademicSession>(
        rows: rows,
        rowActions: (session) => <Widget>[
          if (canManage && !session.isCurrent)
            IconButton(
              tooltip: context.tr('academics.setCurrent'),
              icon: const Icon(Icons.check_circle_outline, size: 17),
              onPressed: () async {
                final actor = ref.read(authControllerProvider);
                if (actor == null) return;
                try {
                  await ref.read(academicsRepositoryProvider).setCurrentSession(actor, session.id);
                  bumpDataFrom(ref);
                } on Object catch (error) {
                  if (context.mounted) showToast(context, describeError(context, error), error: true);
                }
              },
            ),
          if (canManage && !session.isClosed)
            IconButton(
              tooltip: context.tr('academics.closeSession'),
              icon: const Icon(Icons.lock_outline, size: 16),
              onPressed: () async {
                final confirmed = await showConfirmDialog(
                  context,
                  title: context.tr('academics.closeSession'),
                  message: session.name,
                  destructive: true,
                );
                if (!confirmed) return;
                final actor = ref.read(authControllerProvider);
                if (actor == null) return;
                await ref.read(academicsRepositoryProvider).closeSession(actor, session.id);
                bumpDataFrom(ref);
              },
            ),
        ],
        columns: <GridColumn<AcademicSession>>[
          GridColumn<AcademicSession>(
            label: context.tr('label.session'),
            flex: 2,
            value: (s) => s.name,
            sortValue: (s) => s.name,
          ),
          GridColumn<AcademicSession>(
            label: context.tr('label.from'),
            width: 130,
            value: (s) => context.fmt.date(s.startDate),
            sortValue: (s) => s.startDate,
          ),
          GridColumn<AcademicSession>(
            label: context.tr('label.to'),
            width: 130,
            value: (s) => context.fmt.date(s.endDate),
            sortValue: (s) => s.endDate,
          ),
          GridColumn<AcademicSession>(
            label: context.tr('label.status'),
            width: 120,
            value: (s) => s.isClosed ? context.tr('status.closed') : context.tr('status.active'),
            cell: (s) => Row(
              children: <Widget>[
                if (s.isCurrent)
                  Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: EdoraColors.secondary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      context.tr('academics.current'),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(color: EdoraColors.secondary),
                    ),
                  ),
                StatusBadge(status: s.isClosed ? 'closed' : 'active', dense: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ClassesTab extends ConsumerWidget {
  const _ClassesTab({required this.canManage});

  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final classes = ref.watch(classesProvider);
    return AsyncContent<List<SchoolClass>>(
        value: classes,
        isEmpty: (rows) => rows.isEmpty,
        emptyTitle: context.tr('students.empty'),
        emptyIcon: Icons.class_outlined,
        builder: (rows) => ListView(
          children: <Widget>[
          for (final schoolClass in rows)
            Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: PanelCard(
                  title: '${schoolClass.name} · ${schoolClass.studentCount} ${context.tr('label.students')}',
                  actions: <Widget>[
                    if (canManage)
                      TextButton(
                        onPressed: () => _addSection(context, ref, schoolClass),
                        child: Text(context.tr('academics.newSection')),
                      ),
                  ],
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      if (schoolClass.sections.isEmpty)
                        Text(
                          context.tr('academics.sections'),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: context.tokens.mutedText),
                        ),
                      for (final section in schoolClass.sections)
                        Chip(
                          avatar: const Icon(Icons.meeting_room_outlined, size: 14),
                          label: Text(
                            '${section.name}${section.capacity == null ? '' : ' · ${section.capacity}'}',
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
      ),
    );
  }

  Future<void> _addSection(BuildContext context, WidgetRef ref, SchoolClass schoolClass) async {
    final actor = ref.read(authControllerProvider);
    if (actor == null) return;
    final saved = await showEdoraForm(
      context,
      title: context.tr('academics.newSection'),
      fields: <FormFieldSpec>[
        FormFieldSpec(key: 'name', label: context.tr('label.name'), type: FieldType.text, required: true),
        FormFieldSpec(key: 'capacity', label: context.tr('academics.capacity'), type: FieldType.integer),
        FormFieldSpec(key: 'room', label: context.tr('label.room'), type: FieldType.text),
      ],
      onSubmit: (values) async {
        try {
          await ref.read(academicsRepositoryProvider).saveSection(
                actor,
                classId: schoolClass.id,
                name: values['name'] as String? ?? '',
                capacity: values['capacity'] as int?,
                room: values['room'] as String?,
              );
          return null;
        } on AppException catch (error) {
          return error.messageKey;
        }
      },
    );
    if (saved) bumpDataFrom(ref);
  }
}

class _SubjectsTab extends ConsumerWidget {
  const _SubjectsTab({required this.canManage});

  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subjects = ref.watch(subjectsProvider);
    return AsyncContent<List<Subject>>(
      value: subjects,
      isEmpty: (rows) => rows.isEmpty,
      emptyTitle: context.tr('academics.subjects'),
      emptyIcon: Icons.menu_book_outlined,
      builder: (rows) => EdoraDataGrid<Subject>(
        rows: rows,
        rowActions: (subject) => <Widget>[],
        columns: <GridColumn<Subject>>[
          GridColumn<Subject>(label: context.tr('label.name'), flex: 3, value: (s) => s.name, sortValue: (s) => s.name),
          GridColumn<Subject>(label: context.tr('label.class'), width: 140, value: (s) => s.className ?? context.tr('label.all')),
          GridColumn<Subject>(label: context.tr('label.code'), width: 110, value: (s) => s.code ?? '—'),
          GridColumn<Subject>(
            label: context.tr('label.fullMark'),
            width: 110,
            numeric: true,
            value: (s) => context.fmt.number(s.fullMark, decimals: 0),
          ),
          GridColumn<Subject>(
            label: context.tr('label.passMark'),
            width: 110,
            numeric: true,
            value: (s) => context.fmt.number(s.passMark, decimals: 0),
          ),
          GridColumn<Subject>(
            label: context.tr('academics.elective'),
            width: 100,
            value: (s) => s.isElective ? context.tr('action.yes') : context.tr('action.no'),
          ),
        ],
      ),
    );
  }
}

class _GradingTab extends ConsumerWidget {
  const _GradingTab({required this.canManage});

  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final systems = ref.watch(gradingSystemsProvider);
    return AsyncContent<List<GradingSystem>>(
      value: systems,
      isEmpty: (rows) => rows.isEmpty,
      emptyTitle: context.tr('academics.gradingSystems'),
      builder: (rows) => ListView(
        children: <Widget>[
          for (final system in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: PanelCard(
                title: system.name,
                actions: <Widget>[
                  if (system.isDefault)
                    StatusBadge(status: 'active', label: context.tr('academics.current'), dense: true),
                ],
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columnSpacing: 22,
                    columns: <DataColumn>[
                      DataColumn(label: Text(context.tr('label.grade'))),
                      DataColumn(label: Text('${context.tr('label.percentage')} %')),
                      DataColumn(label: Text(context.tr('label.gpa'))),
                      DataColumn(label: Text(context.tr('label.remarks'))),
                    ],
                    rows: <DataRow>[
                      for (final scale in system.scales)
                        DataRow(cells: <DataCell>[
                          DataCell(Text(scale.grade)),
                          DataCell(Text('${context.fmt.number(scale.minPercent, decimals: 0)} – ${context.fmt.number(scale.maxPercent, decimals: 0)}')),
                          DataCell(Text(context.fmt.number(scale.gpa, decimals: 2))),
                          DataCell(Text(scale.remarks ?? '—')),
                        ]),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

Future<void> _promote(BuildContext context, WidgetRef ref, AuthContext? actor) async {
  if (actor == null) return;
  if (!actor.can(Perm.academicsManage)) {
    showToast(context, context.tr('error.permissionDenied'), error: true);
    return;
  }
  final sessions = ref.read(sessionsProvider).valueOrNull ?? const <AcademicSession>[];
  final classes = ref.read(classOptionsProvider).valueOrNull ?? const <LookupOption>[];
  final sections = ref.read(sectionOptionsProvider).valueOrNull ?? const <LookupOption>[];
  if (sessions.length < 2 || classes.isEmpty) {
    showToast(context, context.tr('error.sessionRequired'), error: true);
    return;
  }
  final saved = await showEdoraForm(
    context,
    title: context.tr('academics.promote'),
    description: context.tr('academics.promoteHint'),
    fields: <FormFieldSpec>[
      FormFieldSpec(
        key: 'from_session',
        label: '${context.tr('label.from')} ${context.tr('label.session')}',
        type: FieldType.dropdown,
        required: true,
        options: <FormOption>[for (final s in sessions) FormOption(value: s.id, label: s.name)],
      ),
      FormFieldSpec(
        key: 'to_session',
        label: '${context.tr('label.to')} ${context.tr('label.session')}',
        type: FieldType.dropdown,
        required: true,
        options: <FormOption>[for (final s in sessions) FormOption(value: s.id, label: s.name)],
      ),
      FormFieldSpec(
        key: 'from_class',
        label: '${context.tr('label.from')} ${context.tr('label.class')}',
        type: FieldType.dropdown,
        required: true,
        options: <FormOption>[for (final c in classes) FormOption(value: c.id, label: c.label)],
      ),
      FormFieldSpec(
        key: 'to_class',
        label: '${context.tr('label.to')} ${context.tr('label.class')}',
        type: FieldType.dropdown,
        required: true,
        options: <FormOption>[for (final c in classes) FormOption(value: c.id, label: c.label)],
      ),
      FormFieldSpec(
        key: 'to_section',
        label: '${context.tr('label.to')} ${context.tr('label.section')}',
        type: FieldType.dropdown,
        options: <FormOption>[for (final s in sections) FormOption(value: s.id, label: s.label)],
      ),
    ],
    onSubmit: (values) async {
      final fromSession = values['from_session'] as int?;
      final toSession = values['to_session'] as int?;
      final fromClass = values['from_class'] as int?;
      final toClass = values['to_class'] as int?;
      if (fromSession == null || toSession == null || fromClass == null || toClass == null) {
        return 'validation.required';
      }
      try {
        await ref.read(academicsRepositoryProvider).promote(
              actor,
              fromSessionId: fromSession,
              fromClassId: fromClass,
              toSessionId: toSession,
              toClassId: toClass,
              toSectionId: values['to_section'] as int?,
            );
        return null;
      } on AppException catch (error) {
        return error.messageKey;
      }
    },
  );
  if (saved) {
    bumpDataFrom(ref);
    if (context.mounted) showToast(context, context.tr('academics.promote'));
  }
}

/// Allows the classes tab to add a class (kept out of the tab body for brevity).
Future<void> addClassDialog(BuildContext context, WidgetRef ref) async {
  final actor = ref.read(authControllerProvider);
  if (actor == null) return;
  await showEdoraForm(
    context,
    title: context.tr('academics.newClass'),
    fields: <FormFieldSpec>[
      FormFieldSpec(key: 'name', label: context.tr('label.name'), type: FieldType.text, required: true),
      FormFieldSpec(key: 'code', label: context.tr('label.code'), type: FieldType.text),
      FormFieldSpec(key: 'level', label: context.tr('academics.levelOrder'), type: FieldType.integer),
    ],
    onSubmit: (values) async {
      try {
        await ref.read(academicsRepositoryProvider).saveClass(
              actor,
              name: values['name'] as String? ?? '',
              code: values['code'] as String?,
              levelOrder: values['level'] as int? ?? 0,
            );
        return null;
      } on AppException catch (error) {
        return error.messageKey;
      }
    },
  );
}

Future<void> _newSubject(BuildContext context, WidgetRef ref, AuthContext? actor) async {
  if (actor == null) return;
  final classes = ref.read(classOptionsProvider).valueOrNull ?? const <LookupOption>[];
  final saved = await showEdoraForm(
    context,
    title: context.tr('academics.newSubject'),
    fields: <FormFieldSpec>[
      FormFieldSpec(key: 'name', label: context.tr('label.name'), type: FieldType.text, required: true),
      FormFieldSpec(key: 'code', label: context.tr('label.code'), type: FieldType.text),
      FormFieldSpec(
        key: 'class_id',
        label: context.tr('label.class'),
        type: FieldType.dropdown,
        options: <FormOption>[for (final c in classes) FormOption(value: c.id, label: c.label)],
      ),
      FormFieldSpec(key: 'full', label: context.tr('label.fullMark'), type: FieldType.integer, initialValue: 100),
      FormFieldSpec(key: 'pass', label: context.tr('label.passMark'), type: FieldType.integer, initialValue: 33),
      FormFieldSpec(key: 'elective', label: context.tr('academics.elective'), type: FieldType.switchField, initialValue: false),
    ],
    onSubmit: (values) async {
      try {
        await ref.read(academicsRepositoryProvider).saveSubject(
              actor,
              name: values['name'] as String? ?? '',
              code: values['code'] as String?,
              classId: values['class_id'] as int?,
              fullMark: ((values['full'] as int?) ?? 100).toDouble(),
              passMark: ((values['pass'] as int?) ?? 33).toDouble(),
              isElective: values['elective'] == true,
            );
        return null;
      } on AppException catch (error) {
        return error.messageKey;
      }
    },
  );
  if (saved) bumpDataFrom(ref);
}

Future<void> _newGrading(BuildContext context, WidgetRef ref, AuthContext? actor) async {
  if (actor == null) return;
  const template = 'A+,80,100,5.00,Excellent\nA,70,79,4.00,Very good\nA-,60,69,3.50,Good\nB,50,59,3.00,Average\nC,40,49,2.00,Below average\nD,33,39,1.00,Pass\nF,0,32,0.00,Fail';
  final saved = await showEdoraForm(
    context,
    title: context.tr('academics.newGrading'),
    description: context.tr('academics.gradingHint'),
    width: 620,
    fields: <FormFieldSpec>[
      FormFieldSpec(key: 'name', label: context.tr('label.name'), type: FieldType.text, required: true, initialValue: 'GPA 5.00'),
      FormFieldSpec(key: 'description', label: context.tr('label.description'), type: FieldType.text),
      FormFieldSpec(
        key: 'scales',
        label: 'grade,min%,max%,gpa,remarks',
        type: FieldType.multiline,
        required: true,
        maxLines: 9,
        fullWidth: true,
        initialValue: template,
      ),
      FormFieldSpec(key: 'default', label: context.tr('academics.current'), type: FieldType.switchField, initialValue: true),
    ],
    onSubmit: (values) async {
      final raw = (values['scales'] as String? ?? '').split(RegExp(r'[\r\n]+'));
      final scales = <GradeScale>[];
      for (final line in raw) {
        if (line.trim().isEmpty) continue;
        final parts = line.split(',');
        if (parts.length < 4) return 'validation.invalidFormat';
        scales.add(
          GradeScale(
            id: 0,
            grade: parts[0].trim(),
            minPercent: double.tryParse(parts[1].trim()) ?? 0,
            maxPercent: double.tryParse(parts[2].trim()) ?? 100,
            gpa: double.tryParse(parts[3].trim()) ?? 0,
            remarks: parts.length > 4 ? parts.sublist(4).join(',').trim() : null,
          ),
        );
      }
      try {
        await ref.read(academicsRepositoryProvider).saveGradingSystem(
              actor,
              name: values['name'] as String? ?? '',
              description: values['description'] as String?,
              scales: scales,
              makeDefault: values['default'] == true,
            );
        return null;
      } on AppException catch (error) {
        return error.messageKey;
      }
    },
  );
  if (saved) bumpDataFrom(ref);
}
