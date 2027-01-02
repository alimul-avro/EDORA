import '../../../core/theme/edora_colors.dart';
import '../../../core/utils/formatters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/providers.dart';
import '../../../core/repositories.dart';
import '../../../core/security/permissions.dart';
import '../../../core/utils/validators.dart';
import '../../../shared/models/examination.dart';
import '../../../shared/widgets/leave_guard.dart';
import '../../../shared/widgets/module_page.dart';
import '../../../shared/widgets/primitives.dart';
import '../../authentication/presentation/auth_providers.dart';

/// Subject-at-a-time marks entry: one column of students, keyboard friendly,
/// with an "absent" toggle per student.
class MarksEntryScreen extends ConsumerStatefulWidget {
  const MarksEntryScreen({super.key, required this.examId});

  final int examId;

  @override
  ConsumerState<MarksEntryScreen> createState() => _MarksEntryScreenState();
}

class _MarksEntryScreenState extends ConsumerState<MarksEntryScreen> {
  MarksSheet? _sheet;
  SubjectMark? _subject;

  /// What the teacher typed, by student and subject, so that another subject can be opened before saving.
  final Map<(int, int), TextEditingController> _controllers = <(int, int), TextEditingController>{};
  final Set<(int, int)> _absent = <(int, int)>{};
  bool _loading = true;
  bool _saving = false;
  String? _error;
  late final LeaveGuard _guard = ref.read(leaveGuardProvider);

  @override
  void initState() {
    super.initState();
    _guard.hold(_mayLeave);
    _load();
  }

  @override
  void dispose() {
    _guard.release(_mayLeave);
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Asks before marks that were not saved yet are dropped.
  Future<bool> _mayLeave() async =>
      _unsaved().isEmpty ||
      await showConfirmDialog(
        context,
        title: context.tr('misc.unsavedTitle'),
        message: context.tr('misc.unsavedMessage'),
        confirmLabel: context.tr('misc.discard'),
      );

  Future<void> _load() async {
    if (_sheet == null) setState(() => _loading = true);
    try {
      final sheet = await ref.read(examinationsRepositoryProvider).marksSheet(examId: widget.examId);
      if (!mounted) return;
      setState(() {
        _sheet = sheet;
        _subject = sheet.subjects.where((s) => s.subjectId == _subject?.subjectId).firstOrNull ?? sheet.subjects.firstOrNull;
        _fill(sheet);
        _loading = false;
        _error = null;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = describeError(context, error);
        _loading = false;
      });
    }
  }

  void _fill(MarksSheet sheet) {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _controllers.clear();
    _absent.clear();
    for (final subject in sheet.subjects) {
      for (final student in sheet.students) {
        final key = (student.id, subject.subjectId);
        final mark = sheet.markFor(student.id, subject.subjectId);
        _controllers[key] = TextEditingController(text: _textOf(mark));
        if (mark?.isAbsent ?? false) _absent.add(key);
      }
    }
  }

  static String _textOf(SubjectMark? mark) {
    final marks = mark?.marks;
    if (marks == null || mark!.isAbsent) return '';
    return marks.toStringAsFixed(marks % 1 == 0 ? 0 : 2);
  }

  /// Only the marks that differ from the loaded ones. The others can be newer on another
  /// teacher's device, and saving them again would bring back the old ones.
  List<MarkEntry> _unsaved() {
    final sheet = _sheet;
    if (sheet == null) return const <MarkEntry>[];
    return <MarkEntry>[
      for (final MapEntry(key: (studentId, subjectId), value: controller) in _controllers.entries)
        if (_entryOf(sheet, studentId, subjectId, controller.text.trim()) case final entry?) entry,
    ];
  }

  MarkEntry? _entryOf(MarksSheet sheet, int studentId, int subjectId, String text) {
    final absent = _absent.contains((studentId, subjectId));
    final before = sheet.markFor(studentId, subjectId);
    if (absent ? (before?.isAbsent ?? false) : text.isEmpty || text == _textOf(before)) return null;
    return MarkEntry(
      studentId: studentId,
      subjectId: subjectId,
      marks: absent ? 0 : Validators.parseAmount(text),
      isAbsent: absent,
    );
  }

  Future<void> _save() async {
    final actor = ref.read(authControllerProvider);
    if (actor == null || _subject == null) return;
    final entries = _unsaved();
    if (entries.isEmpty) return showToast(context, context.tr('exams.marksSaved'));
    setState(() => _saving = true);
    try {
      await ref.read(examinationsRepositoryProvider).saveMarks(actor, examId: widget.examId, entries: entries);
      if (!mounted) return;
      showToast(context, context.tr('exams.marksSaved'));
      await _load();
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
    final sheet = _sheet;
    final actor = ref.watch(authControllerProvider);
    final canEnter = actor?.can(Perm.examsMarks) ?? false;
    final narrow = MediaQuery.sizeOf(context).width < ModulePage.narrowBelow;
    // Another device can change these marks while they are open.
    ref.listen(dataRevisionProvider, (_, __) {
      if (!_loading && !_saving && _unsaved().isEmpty) _load();
    });

    return ModulePage(
      title: context.tr('exams.marksEntry'),
      subtitle: sheet?.exam.name ?? '',
      actions: <Widget>[
        EdoraSecondaryButton(
          label: context.tr('results.title'),
          icon: Icons.workspace_premium_outlined,
          onPressed: () => context.go('/results'),
        ),
        if (canEnter)
          EdoraPrimaryButton(
            label: context.tr('action.save'),
            icon: Icons.save_outlined,
            busy: _saving,
            onPressed: _subject == null ? null : _save,
          ),
      ],
      toolbar: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          ToolbarField(
            width: 240,
            child: DropdownButtonFormField<int>(
              initialValue: _subject?.subjectId,
              isExpanded: true,
              decoration: InputDecoration(labelText: context.tr('label.subject'), isDense: true),
              items: <DropdownMenuItem<int>>[
                for (final subject in sheet?.subjects ?? const <SubjectMark>[])
                  DropdownMenuItem(value: subject.subjectId, child: Text(subject.subjectName)),
              ],
              onChanged: (value) {
                setState(() {
                  _subject = sheet?.subjects.firstWhere((s) => s.subjectId == value, orElse: () => sheet.subjects.first);
                });
              },
            ),
          ),
          if (_subject != null)
            Text(
              '${context.tr('exams.fullMark')} ${context.fmt.number(_subject!.fullMark, decimals: 0)} · '
              '${context.tr('exams.passMark')} ${context.fmt.number(_subject!.passMark, decimals: 0)}',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: context.tokens.mutedText),
            ),
        ],
      ),
      child: _loading
          ? const LoadingState()
          : _error != null
              ? ErrorState(message: _error!, onRetry: _load)
              : sheet == null || sheet.isEmpty
                  ? EmptyState(title: context.tr('exams.noSchedule'), icon: Icons.grid_on_outlined)
                  : Column(
                      children: <Widget>[
                        Text(
                          context.tr('exams.enterMarksHint'),
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: context.tokens.mutedText),
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: ListView.separated(
                            itemCount: sheet.students.length,
                            separatorBuilder: (context, index) => const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final student = sheet.students[index];
                              final key = (student.id, _subject!.subjectId);
                              final absent = _absent.contains(key);
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                child: Row(
                                  children: <Widget>[
                                    SizedBox(
                                      width: narrow ? 24 : 34,
                                      child: Text(
                                        student.fullName.isEmpty ? '${index + 1}' : '${index + 1}',
                                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                              color: context.tokens.mutedText,
                                            ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Row(
                                        children: <Widget>[
                                          if (!narrow) ...<Widget>[
                                            InitialsAvatar(name: student.fullName, size: 28),
                                            const SizedBox(width: 8),
                                          ],
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: <Widget>[
                                                Text(student.fullName, style: Theme.of(context).textTheme.bodyMedium),
                                                Text(
                                                  narrow || student.className == null ? student.studentUid : '${student.studentUid} · ${student.classLabel}',
                                                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                                        color: context.tokens.mutedText,
                                                      ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    SizedBox(
                                      width: narrow ? 72 : 90,
                                      child: TextField(
                                        key: ValueKey<(int, int)>(key),
                                        controller: _controllers[key],
                                        enabled: canEnter && !absent,
                                        textAlign: TextAlign.right,
                                        keyboardType: TextInputType.number,
                                        decoration: const InputDecoration(isDense: true, hintText: '—'),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    FilterChip(
                                      label: Text(context.tr('exams.absentMark')),
                                      selected: absent,
                                      onSelected: canEnter
                                          ? (value) => setState(() {
                                                if (value) {
                                                  _absent.add(key);
                                                } else {
                                                  _absent.remove(key);
                                                }
                                              })
                                          : null,
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
    );
  }
}
