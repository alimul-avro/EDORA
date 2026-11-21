import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/repositories.dart';
import '../../core/theme/edora_colors.dart';
import '../models/people.dart';
import 'primitives.dart';

Future<void> showQuickSearch(BuildContext context, WidgetRef ref) async {
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => const _QuickSearchDialog(),
  );
}

class _QuickSearchDialog extends ConsumerStatefulWidget {
  const _QuickSearchDialog();

  @override
  ConsumerState<_QuickSearchDialog> createState() => _QuickSearchDialogState();
}

class _QuickSearchDialogState extends ConsumerState<_QuickSearchDialog> {
  final _controller = TextEditingController();
  List<Student> _results = const <Student>[];
  bool _loading = false;
  String _lastQuery = '';

  @override
  void initState() {
    super.initState();
    _search('');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _search(String query) async {
    if (query == _lastQuery && _results.isNotEmpty) return;
    _lastQuery = query;
    setState(() => _loading = true);
    try {
      final students = await ref.read(studentsRepositoryProvider).list(query: query, limit: 12);
      if (!mounted) return;
      setState(() {
        _results = students;
        _loading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Dialog(
      alignment: Alignment.topCenter,
      insetPadding: const EdgeInsets.only(top: 90, left: 20, right: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 480),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: _controller,
                autofocus: true,
                onChanged: (value) => _search(value),
                decoration: InputDecoration(
                  hintText: context.tr('students.searchHint'),
                  prefixIcon: const Icon(Icons.search, size: 18),
                  suffixIcon: _loading
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: _results.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 26),
                        child: Text(
                          context.tr('students.empty'),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: tokens.mutedText),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: _results.length,
                        separatorBuilder: (context, index) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final student = _results[index];
                          return ListTile(
                            dense: true,
                            leading: InitialsAvatar(name: student.fullName, size: 32),
                            title: Text(student.fullName),
                            subtitle: Text('${student.studentUid} · ${student.classLabel}'),
                            trailing: StatusBadge(status: student.status, dense: true),
                            onTap: () {
                              Navigator.pop(context);
                              context.go('/students/${student.id}');
                            },
                          );
                        },
                      ),
              ),
              const SizedBox(height: 6),
              Row(
                children: <Widget>[
                  Text(
                    context.tr('misc.keyboardHint'),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(color: tokens.mutedText),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(context.tr('action.close')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small helper used by search results elsewhere.
Widget searchResultTile(Student student, VoidCallback onTap) => ListTile(
      leading: InitialsAvatar(name: student.fullName),
      title: Text(student.fullName),
      subtitle: Text(student.classLabel),
      trailing: Icon(Icons.chevron_right, color: EdoraColors.mutedText),
      onTap: onTap,
    );
