import '../../../core/utils/formatters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/providers.dart';
import '../../../core/repositories.dart';
import '../../../core/security/permissions.dart';
import '../../../core/utils/app_exceptions.dart';
import '../../../shared/models/people.dart';
import '../../../shared/widgets/edora_data_grid.dart';
import '../../../shared/widgets/edora_form_dialog.dart';
import '../../../shared/widgets/module_page.dart';
import '../../../shared/widgets/primitives.dart';
import '../../authentication/presentation/auth_providers.dart';

class GuardiansScreen extends ConsumerStatefulWidget {
  const GuardiansScreen({super.key});

  @override
  ConsumerState<GuardiansScreen> createState() => _GuardiansScreenState();
}

class _GuardiansScreenState extends ConsumerState<GuardiansScreen> {
  final _search = TextEditingController();
  late Future<List<Guardian>> _future = _load();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<List<Guardian>> _load() => ref.read(guardiansRepositoryProvider).list(search: _search.text);

  void _reload() => setState(() {
        _future = _load();
      });

  @override
  Widget build(BuildContext context) {
    ref.listen(dataRevisionProvider, (_, __) => _reload());
    final actor = ref.watch(authControllerProvider);
    final canManage = actor?.can(Perm.guardiansManage) ?? false;
    return ModulePage(
      title: context.tr('guardians.title'),
      subtitle: context.tr('guardians.subtitle'),
      actions: <Widget>[
        if (canManage)
          EdoraPrimaryButton(
            label: context.tr('guardians.new'),
            icon: Icons.person_add_alt_1_outlined,
            onPressed: () => _openForm(actor),
          ),
      ],
      toolbar: SizedBox(
        width: 300,
        child: EdoraSearchBar(
          controller: _search,
          hint: context.tr('action.search'),
          onChanged: (_) => _reload(),
        ),
      ),
      child: FutureBuilder<List<Guardian>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.isFirstLoad) return const LoadingState();
          if (snapshot.hasError) {
            return ErrorState(message: describeError(context, snapshot.error!), onRetry: _reload);
          }
          final guardians = snapshot.data ?? const <Guardian>[];
          if (guardians.isEmpty) return EmptyState(title: context.tr('guardians.empty'), icon: Icons.family_restroom_outlined);
          return EdoraDataGrid<Guardian>(
            rows: guardians,
            onTap: (guardian) => _showLinked(guardian),
            rowActions: (guardian) => <Widget>[
              IconButton(
                icon: const Icon(Icons.visibility_outlined, size: 17),
                tooltip: context.tr('guardians.linkedStudents'),
                onPressed: () => _showLinked(guardian),
              ),
              if (canManage)
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  tooltip: context.tr('action.edit'),
                  onPressed: () => _openForm(actor, guardian: guardian),
                ),
            ],
            columns: <GridColumn<Guardian>>[
              GridColumn<Guardian>(
                label: context.tr('label.name'),
                flex: 3,
                value: (g) => g.fullName,
                sortValue: (g) => g.fullName,
                cell: (g) => Row(
                  children: <Widget>[
                    InitialsAvatar(name: g.fullName, size: 28),
                    const SizedBox(width: 8),
                    Expanded(child: Text(g.fullName, overflow: TextOverflow.ellipsis)),
                  ],
                ),
              ),
              GridColumn<Guardian>(label: context.tr('label.relation'), width: 130, value: (g) => g.relation ?? '—'),
              GridColumn<Guardian>(label: context.tr('label.phone'), width: 140, value: (g) => g.phone ?? '—'),
              GridColumn<Guardian>(label: context.tr('label.occupation'), width: 150, value: (g) => g.occupation ?? '—'),
              GridColumn<Guardian>(
                label: context.tr('guardians.linkedStudents'),
                width: 120,
                numeric: true,
                value: (g) => context.fmt.number(g.linkedStudents),
                sortValue: (g) => g.linkedStudents,
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openForm(AuthContext? actor, {Guardian? guardian}) async {
    if (actor == null) return;
    final saved = await showEdoraForm(
      context,
      title: guardian == null ? context.tr('guardians.new') : context.tr('action.edit'),
      fields: <FormFieldSpec>[
        FormFieldSpec(key: 'name', label: context.tr('label.name'), type: FieldType.text, required: true),
        FormFieldSpec(key: 'relation', label: context.tr('label.relation'), type: FieldType.text),
        FormFieldSpec(key: 'phone', label: context.tr('label.phone'), type: FieldType.text),
        FormFieldSpec(key: 'alt_phone', label: '${context.tr('label.phone')} 2', type: FieldType.text),
        FormFieldSpec(key: 'email', label: context.tr('label.email'), type: FieldType.text),
        FormFieldSpec(key: 'occupation', label: context.tr('label.occupation'), type: FieldType.text),
        FormFieldSpec(key: 'national_id', label: 'National ID', type: FieldType.text),
        FormFieldSpec(
          key: 'is_emergency',
          label: context.tr('label.emergencyContact'),
          type: FieldType.switchField,
          initialValue: guardian?.isEmergency ?? false,
        ),
        FormFieldSpec(key: 'address', label: context.tr('label.address'), type: FieldType.multiline, fullWidth: true),
      ],
      initialValues: <String, Object?>{
        if (guardian != null) ...<String, Object?>{
          'name': guardian.fullName,
          'relation': guardian.relation,
          'phone': guardian.phone,
          'alt_phone': guardian.altPhone,
          'email': guardian.email,
          'occupation': guardian.occupation,
          'national_id': guardian.nationalId,
          'is_emergency': guardian.isEmergency,
          'address': guardian.address,
        },
      },
      onSubmit: (values) async {
        try {
          final repository = ref.read(guardiansRepositoryProvider);
          if (guardian == null) {
            await repository.create(
              actor,
              fullName: values['name'] as String? ?? '',
              relation: values['relation'] as String?,
              phone: values['phone'] as String?,
              altPhone: values['alt_phone'] as String?,
              email: values['email'] as String?,
              occupation: values['occupation'] as String?,
              address: values['address'] as String?,
              nationalId: values['national_id'] as String?,
              isEmergency: values['is_emergency'] == true,
            );
          } else {
            await repository.update(
              actor,
              guardian.id,
              fullName: values['name'] as String? ?? '',
              relation: values['relation'] as String?,
              phone: values['phone'] as String?,
              altPhone: values['alt_phone'] as String?,
              email: values['email'] as String?,
              occupation: values['occupation'] as String?,
              address: values['address'] as String?,
              nationalId: values['national_id'] as String?,
              isEmergency: values['is_emergency'] == true,
            );
          }
          return null;
        } on AppException catch (error) {
          return error.messageKey;
        }
      },
    );
    if (saved) _reload();
  }

  Future<void> _showLinked(Guardian guardian) async {
    final students = await ref.read(guardiansRepositoryProvider).studentsOf(guardian.id);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(guardian.fullName),
        content: SizedBox(
          width: 380,
          child: students.isEmpty
              ? Text(dialogContext.tr('students.empty'))
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    for (final student in students)
                      ListTile(
                        dense: true,
                        leading: InitialsAvatar(name: student.fullName, size: 28),
                        title: Text(student.fullName),
                        subtitle: Text('${student.studentUid} · ${student.classLabel}'),
                        trailing: StatusBadge(status: student.status, dense: true),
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
}
