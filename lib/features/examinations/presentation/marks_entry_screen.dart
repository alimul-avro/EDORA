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
  final Map<int, TextEditingController> _controllers = <int, TextEditingController>{};
  final Set<int> _absent = <int>{};
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final sheet = await ref.read(examinationsRepositoryProvider).marksSheet(examId: widget.examId);
      if (!mounted) return;
      setState(() {
        _sheet = sheet;
        _subject = sheet.subjects.firstOrNull;
        _applySubject();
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

  void _applySubject() {
    final sheet = _sheet;
    final subject = _subject;
    if (sheet == null || subject == null) return;
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _controllers.clear();
    _absent.clear();
    for (final student in sheet.students) {
      final mark = sheet.markFor(student.id, subject.subjectId);
      _controllers[student.id] = TextEditingController(
        text: mark?.marks == null ? '' : mark!.marks!.toStringAsFixed(mark.marks! % 1 == 0 ? 0 : 2),
      );
      if (mark?.isAbsent ?? false) _absent.add(student.id);
    }
  }

  Future<void> _save() async {
    final actor = ref.read(authControllerProvider);
    final subject = _subject;
    if (actor == null || subject == null) return;
    final entries = <MarkEntry>[];
    for (final student in _sheet!.students) {
      final text = _controllers[student.id]?.text.trim() ?? '';
      final absent = _absent.contains(student.id);
      if (text.isEmpty && !absent) continue;
      entries.add(
        MarkEntry(
          studentId: student.id,
          subjectId: subject.subjectId,
          marks: absent ? 0 : Validators.parseAmount(text),
          isAbsent: absent,
        ),
      );
    }
    if (entries.isEmpty) return;
    setState(() => _saving = true);
    try {
      await ref.read(examinationsRepositoryProvider).saveMarks(actor, examId: widget.examId, entries: entries);
      if (!mounted) return;
      showToast(context, context.tr('exams.marksSaved'));
      bumpDataFrom(ref);
      await _load();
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
      toolbar: Row(
        children: <Widget>[
          SizedBox(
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
                  _applySubject();
                });
              },
            ),
          ),
          const SizedBox(width: 12),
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
                              final absent = _absent.contains(student.id);
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                child: Row(
                                  children: <Widget>[
                                    SizedBox(
                                      width: 34,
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
                                          InitialsAvatar(name: student.fullName, size: 28),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: <Widget>[
                                                Text(student.fullName, style: Theme.of(context).textTheme.bodyMedium),
                                                Text(
                                                  '${student.studentUid} · ${student.classLabel}',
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
                                      width: 90,
                                      child: TextField(
                                        controller: _controllers[student.id],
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
                                                  _absent.add(student.id);
                                                } else {
                                                  _absent.remove(student.id);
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
