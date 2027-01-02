import '../../../core/utils/formatters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/providers.dart';
import '../../../core/repositories.dart';
import '../../../core/security/permissions.dart';
import '../../../core/services/pdf/pdf_service.dart';
import '../../../core/theme/edora_colors.dart';
import '../../../core/utils/app_exceptions.dart';
import '../../../shared/models/academic.dart';
import '../../../shared/widgets/edora_form_dialog.dart';
import '../../../shared/widgets/module_page.dart';
import '../../../shared/widgets/primitives.dart';
import '../../academics/presentation/academics_providers.dart';
import '../../authentication/presentation/auth_providers.dart';
import '../data/timetable_repository.dart';

class TimetableScreen extends ConsumerStatefulWidget {
  const TimetableScreen({super.key});

  @override
  ConsumerState<TimetableScreen> createState() => _TimetableScreenState();
}

class _TimetableScreenState extends ConsumerState<TimetableScreen> {
  int? _sectionId;
  Future<List<TimetableSlot>>? _future;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _openFirst());
  }

  /// Shows the first section's routine right away instead of an empty page.
  Future<void> _openFirst() async {
    final sections = await ref.read(sectionOptionsProvider.future);
    if (!mounted) return;
    await ref.read(currentSessionProvider.future);
    if (!mounted || _sectionId != null || sections.isEmpty) return;
    _sectionId = sections.first.id;
    _load();
  }

  void _load() {
    final sectionId = _sectionId;
    final session = ref.read(currentSessionProvider).valueOrNull;
    if (sectionId == null || session == null) {
      setState(() => _future = null);
      return;
    }
    setState(() {
      _future = ref.read(timetableRepositoryProvider).slots(sessionId: session.id, sectionId: sectionId);
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(dataRevisionProvider, (_, __) => _load());
    final actor = ref.watch(authControllerProvider);
    final sections = ref.watch(sectionOptionsProvider).valueOrNull ?? const <LookupOption>[];
    final session = ref.watch(currentSessionProvider).valueOrNull;
    final canManage = actor?.can(Perm.timetableManage) ?? false;

    return ModulePage(
      title: context.tr('timetable.title'),
      subtitle: context.tr('timetable.subtitle'),
      actions: <Widget>[
        if (canManage)
          EdoraSecondaryButton(
            label: context.tr('timetable.newSlot'),
            icon: Icons.add,
            onPressed: session == null ? null : () => _addSlot(actor, session.id),
          ),
        EdoraPrimaryButton(
          label: context.tr('timetable.print'),
          icon: Icons.print_outlined,
          onPressed: _print,
        ),
      ],
      toolbar: Row(
        children: <Widget>[
          ToolbarField(
            width: 260,
            beside: 48,
            child: DropdownButtonFormField<int>(
              initialValue: _sectionId,
              isExpanded: true,
              decoration: InputDecoration(labelText: context.tr('timetable.selectSection'), isDense: true),
              items: <DropdownMenuItem<int>>[
                for (final section in sections)
                  DropdownMenuItem(value: section.id, child: Text(section.label, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (value) {
                setState(() => _sectionId = value);
                _load();
              },
            ),
          ),
          const SizedBox(width: 10),
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh, size: 18)),
        ],
      ),
      child: _future == null
          ? EmptyState(title: context.tr('timetable.selectSection'), icon: Icons.calendar_month_outlined)
          : FutureBuilder<List<TimetableSlot>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.isFirstLoad) return const LoadingState();
                if (snapshot.hasError) return ErrorState(message: describeError(context, snapshot.error!), onRetry: _load);
                final slots = snapshot.data ?? const <TimetableSlot>[];
                if (slots.isEmpty) return EmptyState(title: context.tr('timetable.empty'), icon: Icons.calendar_month_outlined);
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SingleChildScrollView(
                    child: _grid(slots, canManage, actor, session?.id),
                  ),
                );
              },
            ),
    );
  }

  Widget _grid(List<TimetableSlot> slots, bool canManage, AuthContext? actor, int? sessionId) {
    final periods = slots.map((s) => s.periodNo).toSet().toList()..sort();
    return DataTable(
      columnSpacing: 12,
      headingRowColor: WidgetStatePropertyAll(context.tokens.tableHeader),
      columns: <DataColumn>[
        DataColumn(label: Text(context.tr('label.period'))),
        for (var day = 0; day < 7; day++) DataColumn(label: Text(context.fmt.weekdayShort(day))),
      ],
      rows: <DataRow>[
        for (final period in periods)
          DataRow(
            cells: <DataCell>[
              DataCell(Text('${context.tr('label.period')} ${context.fmt.number(period)}')),
              for (var day = 0; day < 7; day++)
                DataCell(
                  Builder(
                    builder: (cellContext) {
                      final match = slots.where((s) => s.dayOfWeek == day && s.periodNo == period).firstOrNull;
                      if (match == null) {
                        return InkWell(
                          onTap: canManage && sessionId != null ? () => _addSlot(actor, sessionId, day: day, period: period) : null,
                          child: const SizedBox(width: 110, height: 34, child: Icon(Icons.add, size: 13, color: Color(0xFFB6C2D2))),
                        );
                      }
                      return InkWell(
                        onTap: canManage && sessionId != null
                            ? () => _editSlot(actor, sessionId, match)
                            : null,
                        child: Container(
                          width: 128,
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                          decoration: BoxDecoration(
                            color: EdoraColors.secondary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: EdoraColors.secondary.withValues(alpha: 0.3)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                match.subjectName ?? '—',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelMedium,
                              ),
                              Text(
                                match.teacherName ?? match.room ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                      fontSize: 9.5,
                                      color: context.tokens.mutedText,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Future<void> _addSlot(AuthContext? actor, int sessionId, {int? day, int? period}) async {
    if (actor == null || _sectionId == null) return;
    final sections = ref.read(sectionOptionsProvider).valueOrNull ?? const <LookupOption>[];
    final section = sections.where((s) => s.id == _sectionId).firstOrNull;
    final subjects = ref.read(subjectsProvider).valueOrNull ?? const <Subject>[];
    final teachers = await ref.read(employeesRepositoryProvider).teacherOptions();
    if (!mounted) return;
    final saved = await showEdoraForm(
      context,
      title: context.tr('timetable.newSlot'),
      fields: <FormFieldSpec>[
        FormFieldSpec(
          key: 'day',
          label: context.tr('label.day'),
          type: FieldType.dropdown,
          required: true,
          initialValue: day,
          options: <FormOption>[
            for (var i = 0; i < 7; i++) FormOption(value: i, label: context.fmt.weekdayShort(i)),
          ],
        ),
        FormFieldSpec(
          key: 'period',
          label: context.tr('label.period'),
          type: FieldType.integer,
          required: true,
          initialValue: period ?? 1,
        ),
        FormFieldSpec(key: 'start', label: context.tr('label.startTime'), type: FieldType.text, initialValue: '09:00'),
        FormFieldSpec(key: 'end', label: context.tr('label.endTime'), type: FieldType.text, initialValue: '09:45'),
        FormFieldSpec(
          key: 'subject',
          label: context.tr('label.subject'),
          type: FieldType.dropdown,
          options: <FormOption>[for (final subject in subjects) FormOption(value: subject.id, label: subject.name)],
        ),
        FormFieldSpec(
          key: 'teacher',
          label: context.tr('label.teacher'),
          type: FieldType.dropdown,
          options: <FormOption>[for (final teacher in teachers) FormOption(value: teacher.id, label: teacher.label)],
        ),
        FormFieldSpec(key: 'room', label: context.tr('label.room'), type: FieldType.text),
      ],
      onSubmit: (values) async {
        try {
          final classId = section?.parentId;
          if (classId == null) return 'validation.required';
          await ref.read(timetableRepositoryProvider).saveSlot(
                actor,
                sessionId: sessionId,
                classId: classId,
                sectionId: _sectionId!,
                dayOfWeek: values['day'] as int? ?? 0,
                periodNo: values['period'] as int? ?? 1,
                startTime: values['start'] as String? ?? '09:00',
                endTime: values['end'] as String? ?? '09:45',
                subjectId: values['subject'] as int?,
                employeeId: values['teacher'] as int?,
                room: values['room'] as String?,
              );
          return null;
        } on AppException catch (error) {
          return error.messageKey;
        }
      },
    );
    if (saved) _load();
  }

  Future<void> _editSlot(AuthContext? actor, int sessionId, TimetableSlot slot) async {
    if (actor == null) return;
    final confirmed = await showConfirmDialog(
      context,
      title: '${slot.subjectName ?? ''} · ${context.fmt.weekdayShort(slot.dayOfWeek)}',
      message: '${slot.startTime} – ${slot.endTime}\n${slot.teacherName ?? ''}',
      confirmLabel: context.tr('action.delete'),
      destructive: true,
    );
    if (!confirmed) return;
    await ref.read(timetableRepositoryProvider).deleteSlot(actor, slot.id);
    _load();
  }

  Future<void> _print() async {
    final slots = await _future;
    final session = ref.read(currentSessionProvider).valueOrNull;
    if (slots == null || session == null) return;
    final sections = ref.read(sectionOptionsProvider).valueOrNull ?? const <LookupOption>[];
    final label = sections.where((s) => s.id == _sectionId).firstOrNull?.label ?? '';
    final periods = <int>{for (final slot in slots) slot.periodNo}.toList()..sort();
    final grid = <List<String?>>[
      for (final period in periods)
        <String?>[
          for (var day = 0; day < 7; day++)
            () {
              final match = slots.where((s) => s.dayOfWeek == day && s.periodNo == period).firstOrNull;
              if (match == null) return null;
              return '${match.subjectName ?? '—'}\n${match.teacherName ?? ''}';
            }(),
        ],
    ];
    final service = PdfService(ref.read(settingsProvider));
    final bytes = await service.timetable(
      sectionLabel: label,
      sessionName: session.name,
      dayLabels: <String>[for (var i = 0; i < 7; i++) context.fmt.weekdayShort(i)],
      periodLabels: <String>[for (final period in periods) '${context.tr('label.period')} ${context.fmt.number(period)}'],
      grid: grid,
    );
    await service.printDocument(bytes: bytes, name: 'routine-$label');
  }
}
