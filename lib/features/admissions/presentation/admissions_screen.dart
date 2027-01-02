import '../../../core/utils/formatters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/providers.dart';
import '../../../core/repositories.dart';
import '../../../core/security/permissions.dart';
import '../../../core/utils/app_exceptions.dart';
import '../../../shared/models/academic.dart';
import '../../../shared/models/people.dart';
import '../../../shared/widgets/edora_data_grid.dart';
import '../../../shared/widgets/edora_form_dialog.dart';
import '../../../shared/widgets/module_page.dart';
import '../../../shared/widgets/primitives.dart';
import '../../academics/presentation/academics_providers.dart';
import '../../authentication/presentation/auth_providers.dart';

class AdmissionsScreen extends ConsumerStatefulWidget {
  const AdmissionsScreen({super.key});

  @override
  ConsumerState<AdmissionsScreen> createState() => _AdmissionsScreenState();
}

class _AdmissionsScreenState extends ConsumerState<AdmissionsScreen> {
  String _status = 'all';
  late Future<List<AdmissionApplication>> _future = _load();

  Future<List<AdmissionApplication>> _load() =>
      ref.read(admissionsRepositoryProvider).list(status: _status);

  void _reload() => setState(() {
        _future = _load();
      });

  @override
  Widget build(BuildContext context) {
    ref.listen(dataRevisionProvider, (_, __) => _reload());
    final actor = ref.watch(authControllerProvider);
    final canManage = actor?.can(Perm.admissionsManage) ?? false;
    return ModulePage(
      title: context.tr('admissions.title'),
      subtitle: context.tr('admissions.subtitle'),
      actions: <Widget>[
        if (canManage)
          EdoraPrimaryButton(
            label: context.tr('admissions.new'),
            icon: Icons.note_add_outlined,
            onPressed: () => _create(actor),
          ),
      ],
      toolbar: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: <Widget>[
          for (final status in <String>['all', 'pending', 'approved', 'rejected', 'confirmed'])
            ChoiceChip(
              label: Text(status == 'all' ? context.tr('label.all') : context.tr('status.$status')),
              selected: _status == status,
              onSelected: (_) {
                setState(() => _status = status);
                _reload();
              },
            ),
        ],
      ),
      child: FutureBuilder<List<AdmissionApplication>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.isFirstLoad) return const LoadingState();
          if (snapshot.hasError) {
            return ErrorState(message: describeError(context, snapshot.error!), onRetry: _reload);
          }
          final applications = snapshot.data ?? const <AdmissionApplication>[];
          return AsyncContent<List<AdmissionApplication>>(
            value: AsyncValue.data(applications),
            isEmpty: (rows) => rows.isEmpty,
            emptyTitle: context.tr('admissions.empty'),
            emptyIcon: Icons.how_to_reg_outlined,
            builder: (rows) => EdoraDataGrid<AdmissionApplication>(
              rows: rows,
              rowActions: (application) => <Widget>[
                if (canManage && application.isPending) ...<Widget>[
                  IconButton(
                    tooltip: context.tr('action.approve'),
                    icon: const Icon(Icons.check_circle_outline, size: 18, color: EdoraColors_.success),
                    onPressed: () => _decide(actor, application, true),
                  ),
                  IconButton(
                    tooltip: context.tr('action.reject'),
                    icon: const Icon(Icons.cancel_outlined, size: 18),
                    onPressed: () => _decide(actor, application, false),
                  ),
                ],
                if (canManage && application.status == 'approved')
                  IconButton(
                    tooltip: context.tr('admissions.confirmAdmission'),
                    icon: const Icon(Icons.person_add_alt, size: 18),
                    onPressed: () => _confirm(actor, application),
                  ),
              ],
              columns: <GridColumn<AdmissionApplication>>[
                GridColumn<AdmissionApplication>(
                  label: context.tr('label.applicationNo'),
                  width: 132,
                  value: (a) => a.applicationNo,
                  sortValue: (a) => a.applicationNo,
                ),
                GridColumn<AdmissionApplication>(
                  label: context.tr('admissions.applicant'),
                  flex: 3,
                  value: (a) => a.applicantName,
                  sortValue: (a) => a.applicantName,
                ),
                GridColumn<AdmissionApplication>(
                  label: context.tr('label.guardian'),
                  flex: 2,
                  value: (a) => a.guardianName ?? '—',
                ),
                GridColumn<AdmissionApplication>(
                  label: context.tr('admissions.desiredClass'),
                  width: 120,
                  value: (a) => a.desiredClassName ?? '—',
                ),
                GridColumn<AdmissionApplication>(
                  label: context.tr('label.date'),
                  width: 110,
                  value: (a) => context.fmt.date(a.appliedOn),
                  sortValue: (a) => a.appliedOn,
                ),
                GridColumn<AdmissionApplication>(
                  label: context.tr('label.status'),
                  width: 110,
                  value: (a) => context.tr('status.${a.status}'),
                  cell: (a) => StatusBadge(status: a.status, dense: true),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _create(AuthContext? actor) async {
    if (actor == null) return;
    final classes = ref.read(classOptionsProvider).valueOrNull ?? const <LookupOption>[];
    final saved = await showEdoraForm(
      context,
      title: context.tr('admissions.new'),
      fields: <FormFieldSpec>[
        FormFieldSpec(key: 'name', label: context.tr('admissions.applicant'), type: FieldType.text, required: true),
        FormFieldSpec(key: 'gender', label: context.tr('label.gender'), type: FieldType.dropdown, options: <FormOption>[
          FormOption(value: 'male', label: context.tr('label.male')),
          FormOption(value: 'female', label: context.tr('label.female')),
        ]),
        FormFieldSpec(key: 'dob', label: context.tr('label.dob'), type: FieldType.date),
        FormFieldSpec(
          key: 'class_id',
          label: context.tr('admissions.desiredClass'),
          type: FieldType.dropdown,
          options: <FormOption>[for (final c in classes) FormOption(value: c.id, label: c.label)],
        ),
        FormFieldSpec(key: 'guardian_name', label: context.tr('label.guardian'), type: FieldType.text),
        FormFieldSpec(key: 'guardian_phone', label: '${context.tr('label.guardian')} ${context.tr('label.phone')}', type: FieldType.text),
        FormFieldSpec(key: 'guardian_email', label: '${context.tr('label.guardian')} ${context.tr('label.email')}', type: FieldType.text),
        FormFieldSpec(key: 'previous_school', label: context.tr('label.previousSchool'), type: FieldType.text),
        FormFieldSpec(key: 'documents', label: context.tr('admissions.documents'), type: FieldType.text),
        FormFieldSpec(key: 'address', label: context.tr('label.address'), type: FieldType.multiline, fullWidth: true),
      ],
      onSubmit: (values) async {
        try {
          await ref.read(admissionsRepositoryProvider).create(
                actor,
                applicantName: values['name'] as String? ?? '',
                gender: values['gender'] as String?,
                dob: values['dob'] as DateTime?,
                guardianName: values['guardian_name'] as String?,
                guardianPhone: values['guardian_phone'] as String?,
                guardianEmail: values['guardian_email'] as String?,
                address: values['address'] as String?,
                previousSchool: values['previous_school'] as String?,
                desiredClassId: values['class_id'] as int?,
                documents: (values['documents'] as String?)?.split(',').where((d) => d.trim().isNotEmpty).toList() ??
                    const <String>[],
              );
          return null;
        } on AppException catch (error) {
          return error.messageKey;
        }
      },
    );
    if (saved) _reload();
  }

  Future<void> _decide(AuthContext? actor, AdmissionApplication application, bool approve) async {
    if (actor == null) return;
    try {
      await ref.read(admissionsRepositoryProvider).decide(actor, application.id, approve: approve);
      _reload();
      if (mounted) {
        showToast(
          context,
          approve ? context.tr('status.approved') : context.tr('admissions.rejected'),
        );
      }
    } on Object catch (error) {
      if (mounted) showToast(context, describeError(context, error), error: true);
    }
  }

  Future<void> _confirm(AuthContext? actor, AdmissionApplication application) async {
    if (actor == null) return;
    final classes = ref.read(classOptionsProvider).valueOrNull ?? const <LookupOption>[];
    final sections = ref.read(sectionOptionsProvider).valueOrNull ?? const <LookupOption>[];
    final saved = await showEdoraForm(
      context,
      title: context.tr('admissions.confirmAdmission'),
      description: context.tr('admissions.confirmHint'),
      submitLabel: context.tr('admissions.confirmAdmission'),
      fields: <FormFieldSpec>[
        FormFieldSpec(
          key: 'class_id',
          label: context.tr('label.class'),
          type: FieldType.dropdown,
          required: true,
          initialValue: application.desiredClassId,
          options: <FormOption>[for (final c in classes) FormOption(value: c.id, label: c.label)],
        ),
        FormFieldSpec(
          key: 'section_id',
          label: context.tr('label.section'),
          type: FieldType.dropdown,
          options: <FormOption>[for (final s in sections) FormOption(value: s.id, label: s.label)],
        ),
        FormFieldSpec(key: 'admission_date', label: context.tr('label.admissionDate'), type: FieldType.date, initialValue: DateTime.now()),
      ],
      onSubmit: (values) async {
        final classId = values['class_id'] as int?;
        if (classId == null) return 'validation.required';
        try {
          await ref.read(admissionsRepositoryProvider).confirm(
                actor,
                applicationId: application.id,
                classId: classId,
                sectionId: values['section_id'] as int?,
                sessionId: (await ref.read(currentSessionProvider.future))?.id,
                admissionDate: values['admission_date'] as DateTime?,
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
      if (mounted) showToast(context, context.tr('admissions.confirmed'));
    }
  }
}

/// Local palette alias so this file does not import the theme just for one colour.
abstract final class EdoraColors_ {
  static const success = Color(0xFF16A34A);
}
