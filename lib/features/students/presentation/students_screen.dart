import '../../../core/theme/edora_colors.dart';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/providers.dart';
import '../../../core/repositories.dart';
import '../../../core/security/permissions.dart';
import '../../../core/services/export_service.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/academic.dart';
import '../../../shared/models/people.dart';
import '../../../shared/models/report.dart';
import '../../../shared/widgets/edora_data_grid.dart';
import '../../../shared/widgets/module_page.dart';
import '../../../shared/widgets/primitives.dart';
import '../../academics/presentation/academics_providers.dart';
import '../../authentication/presentation/auth_providers.dart';
import 'student_form.dart';

class StudentsScreen extends ConsumerStatefulWidget {
  const StudentsScreen({super.key});

  @override
  ConsumerState<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends ConsumerState<StudentsScreen> {
  final _search = TextEditingController();
  String _status = 'active';
  int? _classId;
  bool _all = false;
  late Future<(List<Student>, int)> _future = _load();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<(List<Student>, int)> _load({bool all = false}) async {
    final repository = ref.read(studentsRepositoryProvider);
    final (query, status, classId) = (_search.text, _status, _classId);
    final students = await repository.list(
      query: query,
      status: status,
      classId: classId,
      limit: all || _all ? -1 : ListFooter.firstRows,
    );
    final total = students.length < ListFooter.firstRows
        ? students.length
        : await repository.countOf(query: query, status: status, classId: classId);
    return (students, total);
  }

  void _reload() => setState(() {
        _future = _load();
      });

  @override
  Widget build(BuildContext context) {
    ref.listen(dataRevisionProvider, (_, __) => _reload());
    final actor = ref.watch(authControllerProvider);
    final classes = ref.watch(classOptionsProvider).valueOrNull ?? const <LookupOption>[];
    final canManage = actor?.can(Perm.studentsManage) ?? false;

    return ModulePage(
      title: context.tr('students.title'),
      subtitle: context.tr('students.subtitle'),
      actions: <Widget>[
        if (canManage)
          EdoraSecondaryButton(
            label: context.tr('action.import'),
            icon: Icons.upload_file_outlined,
            onPressed: () => _importCsv(actor!),
          ),
        EdoraSecondaryButton(
          label: context.tr('action.exportCsv'),
          icon: Icons.download_outlined,
          onPressed: _export,
        ),
        if (canManage)
          EdoraPrimaryButton(
            label: context.tr('students.new'),
            icon: Icons.person_add_alt_1_outlined,
            onPressed: _create,
          ),
      ],
      toolbar: Wrap(
        spacing: 10,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          ToolbarField(
            width: 280,
            child: EdoraSearchBar(
              controller: _search,
              hint: context.tr('students.searchHint'),
              onChanged: (value) => _reload(),
            ),
          ),
          ToolbarField(
            width: 150,
            share: 0.5,
            beside: 48,
            child: DropdownButtonFormField<String>(
              initialValue: _status,
              isExpanded: true,
              decoration: InputDecoration(labelText: context.tr('label.status'), isDense: true),
              items: <DropdownMenuItem<String>>[
                DropdownMenuItem(value: 'all', child: Text(context.tr('label.all'))),
                for (final status in <String>['active', 'inactive', 'transferred', 'graduated', 'archived'])
                  DropdownMenuItem(value: status, child: Text(context.tr('status.$status'))),
              ],
              onChanged: (value) {
                setState(() => _status = value ?? 'active');
                _reload();
              },
            ),
          ),
          ToolbarField(
            width: 170,
            share: 0.5,
            beside: 48,
            child: DropdownButtonFormField<int?>(
              initialValue: _classId,
              isExpanded: true,
              decoration: InputDecoration(labelText: context.tr('label.class'), isDense: true),
              items: <DropdownMenuItem<int?>>[
                DropdownMenuItem<int?>(value: null, child: Text(context.tr('label.all'))),
                for (final option in classes)
                  DropdownMenuItem<int?>(value: option.id, child: Text(option.label, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (value) {
                setState(() => _classId = value);
                _reload();
              },
            ),
          ),
          IconButton(
            onPressed: _reload,
            icon: const Icon(Icons.refresh, size: 18),
            tooltip: context.tr('action.refresh'),
          ),
        ],
      ),
      child: FutureBuilder<(List<Student>, int)>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.isFirstLoad) return const LoadingState();
          if (snapshot.hasError) {
            return ErrorState(message: describeError(context, snapshot.error!), onRetry: _reload);
          }
          final (students, total) = snapshot.data ?? (const <Student>[], 0);
          if (students.isEmpty) {
            return EmptyState(
              title: context.tr('students.empty'),
              message: context.tr('students.emptyHint'),
              icon: Icons.people_outline,
              action: canManage
                  ? EdoraPrimaryButton(
                      label: context.tr('students.new'),
                      icon: Icons.person_add_alt_1_outlined,
                      onPressed: _create,
                    )
                  : null,
            );
          }
          return Column(
            children: <Widget>[
              Expanded(
                child: EdoraDataGrid<Student>(
                  rows: students,
                  onTap: (student) => context.go('/students/${student.id}'),
                  rowActions: (student) => <Widget>[
                    IconButton(
                      tooltip: context.tr('action.view'),
                      icon: const Icon(Icons.chevron_right, size: 18),
                      onPressed: () => context.go('/students/${student.id}'),
                    ),
                    if (canManage)
                      IconButton(
                        tooltip: context.tr('action.edit'),
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        onPressed: () async {
                          final guardian = (await ref.read(studentsRepositoryProvider).guardiansOf(student.id)).firstOrNull;
                          if (!context.mounted) return;
                          final saved = await showStudentForm(context, ref, student: student, primaryGuardian: guardian);
                          if (saved) {
                            _reload();
                            if (context.mounted) showToast(context, context.tr('students.updated'));
                          }
                        },
                      ),
                  ],
                  columns: <GridColumn<Student>>[
                    GridColumn<Student>(
                      label: context.tr('label.student'),
                      flex: 3,
                      value: (student) => student.fullName,
                      sortValue: (student) => student.fullName,
                      cell: (student) => Row(
                        children: <Widget>[
                          InitialsAvatar(name: student.fullName, size: 30),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  student.fullName,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  student.studentUid,
                                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                        color: context.tokens.mutedText,
                                        fontSize: 10,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    GridColumn<Student>(
                      label: context.tr('label.class'),
                      flex: 2,
                      value: (student) => student.classLabel,
                      sortValue: (student) => student.className ?? '',
                    ),
                    GridColumn<Student>(
                      label: context.tr('label.admissionNo'),
                      width: 132,
                      value: (student) => student.admissionNo,
                      sortValue: (student) => student.admissionNo,
                    ),
                    GridColumn<Student>(
                      label: context.tr('label.phone'),
                      width: 130,
                      value: (student) => student.phone ?? '—',
                    ),
                    GridColumn<Student>(
                      label: context.tr('label.status'),
                      width: 110,
                      value: (student) => context.tr('status.${student.status}'),
                      sortValue: (student) => student.status,
                      cell: (student) => StatusBadge(status: student.status, dense: true),
                    ),
                  ],
                ),
              ),
              ListFooter(
                shown: students.length,
                total: total,
                onShowAll: () {
                  _all = true;
                  _reload();
                },
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _create() async {
    final saved = await showStudentForm(context, ref);
    if (saved) {
      _reload();
      bumpDataFrom(ref);
      if (mounted) showToast(context, context.tr('students.created'));
    }
  }

  Future<void> _export() async {
    final (students, _) = await _load(all: true);
    final table = ReportTable(
      title: context.tr('students.title'),
      columns: <String>['ID', 'Admission', 'Name', 'Class', 'Section', 'Phone', 'Status'],
      rows: students
          .map((s) => <String>[
                s.studentUid,
                s.admissionNo,
                s.fullName,
                s.className ?? '—',
                s.sectionName ?? '—',
                s.phone ?? '—',
                s.status,
              ])
          .toList(growable: false),
    );
    try {
      final path = await ExportService.saveBytes(
        bytes: ExportService.spreadsheetBytes(table, sheetName: 'Students'),
        suggestedName: 'students-${Formatters.isoDate(DateTime.now())}.xls',
        fallbackDirectory: '${Directory.current.path}/exports',
        extensions: <String>['xls'],
      );
      if (mounted) showToast(context, path);
    } on Object catch (error) {
      if (mounted) showToast(context, describeError(context, error), error: true);
    }
  }

  Future<void> _importCsv(AuthContext actor) async {
    try {
      final file = await openFile(acceptedTypeGroups: <XTypeGroup>[
        const XTypeGroup(label: 'CSV', extensions: <String>['csv', 'txt']),
      ]);
      if (file == null) return;
      final content = await File(file.path).readAsString();
      final session = await ref.read(currentSessionProvider.future);
      final outcome = await ref.read(studentsRepositoryProvider).importCsv(
            actor,
            content: content,
            sessionId: session?.id,
          );
      if (mounted) {
        _reload();
        bumpDataFrom(ref);
        showToast(context, context.tr('students.importResult', <Object?>[outcome.imported, outcome.skipped]));
      }
    } on Object catch (error) {
      if (mounted) showToast(context, describeError(context, error), error: true);
    }
  }
}
