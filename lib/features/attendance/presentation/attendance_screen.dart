import '../../../core/utils/formatters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/providers.dart';
import '../../../core/repositories.dart';
import '../../../core/security/permissions.dart';
import '../../../core/theme/edora_colors.dart';
import '../../../shared/models/academic.dart';
import '../../../shared/models/attendance.dart';
import '../../../shared/widgets/leave_guard.dart';
import '../../../shared/widgets/module_page.dart';
import '../../../shared/widgets/primitives.dart';
import '../../academics/presentation/academics_providers.dart';
import '../../authentication/presentation/auth_providers.dart';

/// Daily attendance for students and employees with duplicate-entry protection
/// and a monthly summary.
class AttendanceScreen extends ConsumerStatefulWidget {
  const AttendanceScreen({super.key});

  @override
  ConsumerState<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends ConsumerState<AttendanceScreen> {
  bool _employees = false;
  DateTime _date = DateTime.now();
  int? _sectionId;
  List<AttendanceEntry> _entries = const <AttendanceEntry>[];
  List<AttendanceEntry> _loaded = const <AttendanceEntry>[];
  int _sheetKey = 0;
  bool _loading = true;
  bool _saving = false;
  String? _error;
  late final LeaveGuard _guard = ref.read(leaveGuardProvider);

  @override
  void initState() {
    super.initState();
    _guard.hold(_mayLeaveSheet);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _guard.release(_mayLeaveSheet);
    super.dispose();
  }

  List<AttendanceEntry> get _unsaved => AttendanceEntry.changed(_loaded, _entries);

  /// Asks before marks that were not saved yet are dropped.
  Future<bool> _mayLeaveSheet() async =>
      _unsaved.isEmpty ||
      await showConfirmDialog(
        context,
        title: context.tr('misc.unsavedTitle'),
        message: context.tr('misc.unsavedMessage'),
        confirmLabel: context.tr('misc.discard'),
      );

  Future<void> _load({bool quiet = false}) async {
    setState(() {
      _loading = !quiet;
      _error = null;
    });
    try {
      final repository = ref.read(attendanceRepositoryProvider);
      final session = await ref.read(currentSessionProvider.future);
      List<AttendanceEntry> entries;
      if (_employees) {
        entries = await repository.employeeSheet(date: _date);
      } else {
        if (session == null) {
          setState(() {
            _entries = _loaded = const <AttendanceEntry>[];
            _loading = false;
          });
          return;
        }
        final sectionId = _sectionId ?? (await ref.read(sectionOptionsProvider.future)).firstOrNull?.id;
        _sectionId = sectionId;
        entries = sectionId == null
            ? const <AttendanceEntry>[]
            : await repository.studentSheet(sessionId: session.id, sectionId: sectionId, date: _date);
      }
      if (!mounted) return;
      setState(() {
        _entries = _loaded = entries;
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = describeError(context, error);
        _loading = false;
      });
    }
  }

  Future<void> _save() async {
    final actor = ref.read(authControllerProvider);
    if (actor == null) return;
    setState(() => _saving = true);
    try {
      if (!_entries.any((e) => e.isMarked)) {
        throw StateError('nothing marked');
      }
      final marked = _unsaved;
      final repository = ref.read(attendanceRepositoryProvider);
      if (marked.isEmpty) {
        // Everything on the sheet is saved already.
      } else if (_employees) {
        await repository.saveEmployeeAttendance(actor, date: _date, entries: marked, allowCorrection: true);
      } else {
        await repository.saveStudentAttendance(actor, date: _date, entries: marked, allowCorrection: true);
      }
      if (!mounted) return;
      showToast(context, context.tr('attendance.saved'));
      await _load(quiet: true);
      if (!mounted) return;
      bumpDataFrom(ref);
    } on Object catch (error) {
      if (!mounted) return;
      showToast(context, describeError(context, error), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sections = ref.watch(sectionOptionsProvider).valueOrNull ?? const <LookupOption>[];
    final actor = ref.watch(authControllerProvider);
    // Another device can change this sheet while it is open.
    ref.listen(dataRevisionProvider, (_, __) {
      if (!_loading && !_saving && _unsaved.isEmpty) _load(quiet: true);
    });
    final narrow = MediaQuery.sizeOf(context).width < ModulePage.narrowBelow;
    final markedCount = _entries.where((e) => e.status != null).length;

    return ModulePage(
      title: context.tr('attendance.title'),
      subtitle: context.tr('attendance.subtitle'),
      actions: <Widget>[
        EdoraSecondaryButton(
          label: context.tr('attendance.monthly'),
          icon: Icons.table_chart_outlined,
          onPressed: () => _monthlyReport(sections),
        ),
        EdoraPrimaryButton(
          label: context.tr('action.save'),
          icon: Icons.save_outlined,
          busy: _saving,
          onPressed: _entries.isEmpty ? null : _save,
        ),
      ],
      toolbar: Wrap(
        spacing: 10,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          SegmentedButton<bool>(
            segments: <ButtonSegment<bool>>[
              ButtonSegment(value: false, label: Text(context.tr('attendance.studentsTab')), icon: const Icon(Icons.people_outline, size: 16)),
              ButtonSegment(value: true, label: Text(context.tr('attendance.employeesTab')), icon: const Icon(Icons.badge_outlined, size: 16)),
            ],
            selected: <bool>{_employees},
            onSelectionChanged: (selection) async {
              if (!await _mayLeaveSheet() || !mounted) return;
              setState(() => _employees = selection.first);
              _load();
            },
          ),
          OutlinedButton.icon(
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _date,
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
              );
              if (picked != null && await _mayLeaveSheet() && mounted) {
                setState(() => _date = picked);
                _load();
              }
            },
            icon: const Icon(Icons.calendar_today_outlined, size: 16),
            label: Text(context.fmt.date(_date)),
          ),
          if (!_employees)
            ToolbarField(
              width: 210,
              child: DropdownButtonFormField<int>(
                key: ValueKey<int>(_sheetKey),
                initialValue: _sectionId,
                isExpanded: true,
                decoration: InputDecoration(labelText: context.tr('attendance.selectSection'), isDense: true),
                items: <DropdownMenuItem<int>>[
                  for (final section in sections)
                    DropdownMenuItem(value: section.id, child: Text(section.label, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (value) async {
                  final leave = await _mayLeaveSheet();
                  if (!mounted) return;
                  if (!leave) return setState(() => _sheetKey++); // Shows the old choice again.
                  setState(() => _sectionId = value);
                  _load();
                },
              ),
            ),
          Text(
            context.tr('attendance.markedOf', <Object?>[
              context.fmt.number(markedCount),
              context.fmt.number(_entries.length),
            ]),
            style: Theme.of(context).textTheme.labelMedium?.copyWith(color: context.tokens.mutedText),
          ),
        ],
      ),
      child: _loading
          ? const LoadingState()
          : _error != null
              ? ErrorState(message: _error!, onRetry: _load)
              : _entries.isEmpty
                  ? EmptyState(
                      title: context.tr(_employees ? 'staff.empty' : 'attendance.noStudents'),
                      icon: Icons.fact_check_outlined,
                    )
                  : Column(
                      children: <Widget>[
                        Expanded(
                          child: ListView.separated(
                            itemCount: _entries.length,
                            separatorBuilder: (context, index) => const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final entry = _entries[index];
                              final person = Row(
                                  children: <Widget>[
                                    SizedBox(
                                      width: 34,
                                      child: Text(
                                        entry.rollNo == null ? '${index + 1}' : context.fmt.number(entry.rollNo!),
                                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                              color: context.tokens.mutedText,
                                            ),
                                      ),
                                    ),
                                    InitialsAvatar(name: entry.name, size: 30),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(entry.name, style: Theme.of(context).textTheme.bodyMedium),
                                          if (entry.label != null)
                                            Text(
                                              entry.label!,
                                              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                                    color: context.tokens.mutedText,
                                                  ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    if (!narrow) _statusSelector(index, entry, actor),
                                  ],
                              );
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                child: narrow
                                    ? Column(
                                        crossAxisAlignment: CrossAxisAlignment.stretch,
                                        children: <Widget>[
                                          person,
                                          const SizedBox(height: 6),
                                          _statusSelector(index, entry, actor, wide: true),
                                        ],
                                      )
                                    : person,
                              );
                            },
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Row(
                            children: <Widget>[
                              OutlinedButton.icon(
                                onPressed: () => setState(() {
                                  _entries = <AttendanceEntry>[
                                    for (final entry in _entries) entry.isMarked ? entry : entry.copyWith(status: 'present'),
                                  ];
                                }),
                                icon: const Icon(Icons.done_all, size: 16),
                                label: Text(context.tr('attendance.markAll')),
                              ),
                              const Spacer(),
                              EdoraPrimaryButton(
                                label: context.tr('action.save'),
                                icon: Icons.save_outlined,
                                busy: _saving,
                                onPressed: _save,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
    );
  }

  /// The four choices; [wide] spreads them over the row, for a thumb.
  Widget _statusSelector(int index, AttendanceEntry entry, AuthContext? actor, {bool wide = false}) {
    const statuses = <String>['present', 'absent', 'late', 'leave'];
    final allowed = actor?.can(Perm.attendanceMark) ?? false;
    final choices = <Widget>[
        for (final status in statuses)
          InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: allowed
                ? () => setState(() {
                      _entries = <AttendanceEntry>[
                        for (var i = 0; i < _entries.length; i++)
                          i == index ? _entries[i].copyWith(status: status) : _entries[i],
                      ];
                    })
                : null,
            child: Container(
              alignment: wide ? Alignment.center : null,
              padding: EdgeInsets.symmetric(horizontal: wide ? 2 : 9, vertical: wide ? 10 : 5),
              decoration: BoxDecoration(
                color: entry.status == status
                    ? context.tokens.forStatus(status).withValues(alpha: 0.16)
                    : Colors.transparent,
                border: Border.all(
                  color: entry.status == status ? context.tokens.forStatus(status) : context.tokens.border,
                ),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                context.tr('status.$status'),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: entry.status == status ? context.tokens.forStatus(status) : context.tokens.mutedText,
                    ),
              ),
            ),
          ),
    ];
    if (!wide) return Wrap(spacing: 4, children: choices);
    return Row(
      children: <Widget>[
        for (final (i, choice) in choices.indexed) ...<Widget>[
          if (i > 0) const SizedBox(width: 6),
          Expanded(child: choice),
        ],
      ],
    );
  }

  Future<void> _monthlyReport(List<LookupOption> sections) async {
    final session = await ref.read(currentSessionProvider.future);
    if (session == null || _sectionId == null) {
      if (mounted) showToast(context, context.tr('error.sessionRequired'), error: true);
      return;
    }
    final rows = await ref.read(attendanceRepositoryProvider).monthlyReport(
          sessionId: session.id,
          sectionId: _sectionId!,
          month: DateTime(_date.year, _date.month),
        );
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${context.tr('attendance.monthly')} · ${context.tr('misc.savedAt', <Object?>['${_date.month}/${_date.year}'])}'),
        content: SizedBox(
          width: 520,
          height: 420,
          child: rows.isEmpty
              ? Text(dialogContext.tr('dash.noData'))
              : SingleChildScrollView(
                  child: DataTable(
                    columns: <DataColumn>[
                      DataColumn(label: Text(context.tr('label.student'))),
                      for (final status in <String>['present', 'absent', 'late', 'leave'])
                        DataColumn(label: Text(context.tr('status.$status')), numeric: true),
                      DataColumn(label: Text(context.tr('attendance.percentage')), numeric: true),
                    ],
                    rows: <DataRow>[
                      for (final row in rows)
                        DataRow(cells: <DataCell>[
                          DataCell(Text(row.name)),
                          DataCell(Text(context.fmt.number(row.present))),
                          DataCell(Text(context.fmt.number(row.absent))),
                          DataCell(Text(context.fmt.number(row.late))),
                          DataCell(Text(context.fmt.number(row.leave))),
                          DataCell(Text(context.fmt.percent(row.ratio))),
                        ]),
                    ],
                  ),
                ),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(dialogContext.tr('action.close'))),
        ],
      ),
    );
  }
}
