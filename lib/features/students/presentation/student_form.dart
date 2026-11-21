import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/repositories.dart';
import '../../../core/utils/app_exceptions.dart';
import '../../../core/utils/validators.dart';
import '../../../shared/models/academic.dart';
import '../../../shared/models/people.dart';
import '../../../shared/widgets/edora_form_dialog.dart';
import '../../academics/presentation/academics_providers.dart';
import '../../authentication/presentation/auth_providers.dart';
import '../data/students_repository.dart';

/// Opens the student create/edit form. Returns true when a record was written.
Future<bool> showStudentForm(
  BuildContext context,
  WidgetRef ref, {
  Student? student,
  Guardian? primaryGuardian,
}) async {
  final classes = ref.read(classOptionsProvider).valueOrNull ?? const <LookupOption>[];
  final sections = ref.read(sectionOptionsProvider).valueOrNull ?? const <LookupOption>[];
  final actor = ref.read(authControllerProvider);

  final genderOptions = <FormOption>[
    FormOption(value: 'male', label: context.tr('label.male')),
    FormOption(value: 'female', label: context.tr('label.female')),
    FormOption(value: 'other', label: context.tr('label.other')),
  ];

  final fields = <FormFieldSpec>[
    FormFieldSpec(
      key: 'full_name',
      label: context.tr('label.name'),
      type: FieldType.text,
      required: true,
      validator: Validators.required,
    ),
    FormFieldSpec(
      key: 'full_name_bn',
      label: context.tr('students.fullNameBn'),
      type: FieldType.text,
    ),
    FormFieldSpec(
      key: 'gender',
      label: context.tr('label.gender'),
      type: FieldType.dropdown,
      options: genderOptions,
    ),
    FormFieldSpec(key: 'dob', label: context.tr('label.dob'), type: FieldType.date),
    FormFieldSpec(key: 'blood_group', label: context.tr('label.bloodGroup'), type: FieldType.text),
    FormFieldSpec(key: 'religion', label: context.tr('label.religion'), type: FieldType.text),
    FormFieldSpec(
      key: 'phone',
      label: context.tr('label.phone'),
      type: FieldType.text,
      validator: Validators.optionalPhone,
    ),
    FormFieldSpec(key: 'email', label: context.tr('label.email'), type: FieldType.text, validator: Validators.email),
    FormFieldSpec(
      key: 'class_id',
      label: context.tr('label.class'),
      type: FieldType.dropdown,
      options: <FormOption>[for (final c in classes) FormOption(value: c.id, label: c.label)],
    ),
    FormFieldSpec(
      key: 'section_id',
      label: context.tr('label.section'),
      type: FieldType.dropdown,
      options: <FormOption>[for (final s in sections) FormOption(value: s.id, label: s.label)],
    ),
    FormFieldSpec(
      key: 'admission_date',
      label: context.tr('label.admissionDate'),
      type: FieldType.date,
      initialValue: student?.admissionDate ?? DateTime.now(),
    ),
    FormFieldSpec(key: 'previous_school', label: context.tr('label.previousSchool'), type: FieldType.text),
    FormFieldSpec(key: 'address', label: context.tr('label.address'), type: FieldType.multiline, fullWidth: true),
    if (student == null) ...<FormFieldSpec>[
      FormFieldSpec(key: 'guardian_name', label: context.tr('label.guardian'), type: FieldType.text),
      FormFieldSpec(key: 'guardian_relation', label: context.tr('label.relation'), type: FieldType.text),
      FormFieldSpec(
        key: 'guardian_phone',
        label: '${context.tr('label.guardian')} ${context.tr('label.phone')}',
        type: FieldType.text,
        validator: Validators.optionalPhone,
      ),
    ],
  ];

  return showEdoraForm(
    context,
    title: student == null ? context.tr('students.new') : context.tr('students.edit'),
    fields: fields,
    initialValues: <String, Object?>{
      if (student != null) ...<String, Object?>{
        'full_name': student.fullName,
        'full_name_bn': student.fullNameBn,
        'gender': student.gender,
        'dob': student.dob,
        'blood_group': student.bloodGroup,
        'religion': student.religion,
        'phone': student.phone,
        'email': student.email,
        'class_id': student.currentClassId,
        'section_id': student.currentSectionId,
        'admission_date': student.admissionDate,
        'previous_school': student.previousSchool,
        'address': student.address,
      },
      if (primaryGuardian != null) ...<String, Object?>{
        'guardian_name': primaryGuardian.fullName,
        'guardian_relation': primaryGuardian.relation,
        'guardian_phone': primaryGuardian.phone,
      },
    },
    onSubmit: (values) async {
      if (actor == null) return 'error.permissionDenied';
      final draft = StudentDraft(
        fullName: values['full_name'] as String? ?? '',
        fullNameBn: values['full_name_bn'] as String?,
        gender: values['gender'] as String?,
        dob: values['dob'] as DateTime?,
        bloodGroup: values['blood_group'] as String?,
        religion: values['religion'] as String?,
        phone: values['phone'] as String?,
        email: values['email'] as String?,
        address: values['address'] as String?,
        admissionDate: values['admission_date'] as DateTime?,
        previousSchool: values['previous_school'] as String?,
        classId: values['class_id'] as int?,
        sectionId: values['section_id'] as int?,
        sessionId: (await ref.read(currentSessionProvider.future))?.id,
        guardian: values['guardian_name'] == null
            ? null
            : GuardianDraft(
                fullName: values['guardian_name'] as String,
                relation: values['guardian_relation'] as String?,
                phone: values['guardian_phone'] as String?,
              ),
      );
      try {
        final repository = ref.read(studentsRepositoryProvider);
        if (student == null) {
          await repository.create(actor, draft);
        } else {
          await repository.update(actor, student.id, draft);
        }
        return null;
      } on AppException catch (error) {
        return error.messageKey;
      }
    },
  );
}
