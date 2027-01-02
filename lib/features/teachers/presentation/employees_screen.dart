import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/providers.dart';
import '../../../core/repositories.dart';
import '../../../core/security/permissions.dart';
import '../../../core/utils/app_exceptions.dart';
import '../../../shared/models/academic.dart';
import '../../../shared/models/finance.dart';
import '../../../shared/models/people.dart';
import '../../../shared/widgets/edora_data_grid.dart';
import '../../../shared/widgets/edora_form_dialog.dart';
import '../../../shared/widgets/module_page.dart';
import '../../../shared/widgets/primitives.dart';
import '../../academics/presentation/academics_providers.dart';
import '../../authentication/presentation/auth_providers.dart';

/// Teachers (`teachersOnly: true`) and non-teaching staff share this screen; the
/// only difference is the `employees.type` filter.
class EmployeesScreen extends ConsumerStatefulWidget {
  const EmployeesScreen({super.key, required this.teachersOnly});

  final bool teachersOnly;

  @override
  ConsumerState<EmployeesScreen> createState() => _EmployeesScreenState();
}

class _EmployeesScreenState extends ConsumerState<EmployeesScreen> {
  final _search = TextEditingController();
  late Future<List<Employee>> _future = _load();

  String get _type => widget.teachersOnly ? 'teacher' : 'staff';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<List<Employee>> _load() =>
      ref.read(employeesRepositoryProvider).list(type: _type, search: _search.text);

  void _reload() => setState(() {
        _future = _load();
      });

  @override
  Widget build(BuildContext context) {
    ref.listen(dataRevisionProvider, (_, __) => _reload());
    final actor = ref.watch(authControllerProvider);
    final canManage = actor?.can(Perm.employeesManage) ?? false;
    return ModulePage(
      title: context.tr(widget.teachersOnly ? 'teachers.title' : 'staff.title'),
      subtitle: context.tr(widget.teachersOnly ? 'teachers.subtitle' : 'staff.subtitle'),
      actions: <Widget>[
        if (canManage)
          EdoraPrimaryButton(
            label: context.tr(widget.teachersOnly ? 'teachers.new' : 'staff.new'),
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
      child: FutureBuilder<List<Employee>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.isFirstLoad) return const LoadingState();
          if (snapshot.hasError) {
            return ErrorState(message: describeError(context, snapshot.error!), onRetry: _reload);
          }
          final employees = snapshot.data ?? const <Employee>[];
          if (employees.isEmpty) {
            return EmptyState(
              title: context.tr('staff.empty'),
              message: context.tr('employees.emptyHint'),
              icon: Icons.badge_outlined,
            );
          }
          return EdoraDataGrid<Employee>(
            rows: employees,
            rowActions: (employee) => <Widget>[
              if (canManage)
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  tooltip: context.tr('action.edit'),
                  onPressed: () => _openForm(actor, employee: employee),
                ),
              if (actor?.can(Perm.payrollManage) ?? false)
                IconButton(
                  icon: const Icon(Icons.payments_outlined, size: 16),
                  tooltip: context.tr('payroll.structures'),
                  onPressed: () => _salaryStructure(actor, employee),
                ),
            ],
            columns: <GridColumn<Employee>>[
              GridColumn<Employee>(
                label: context.tr('label.name'),
                flex: 3,
                value: (e) => e.fullName,
                sortValue: (e) => e.fullName,
                cell: (e) => Row(
                  children: <Widget>[
                    InitialsAvatar(name: e.fullName, size: 28),
                    const SizedBox(width: 8),
                    Expanded(child: Text(e.fullName, overflow: TextOverflow.ellipsis)),
                  ],
                ),
              ),
              GridColumn<Employee>(label: context.tr('label.employeeCode'), width: 128, value: (e) => e.employeeCode),
              GridColumn<Employee>(label: context.tr('label.designation'), width: 150, value: (e) => e.designation),
              GridColumn<Employee>(label: context.tr('label.department'), width: 130, value: (e) => e.department ?? '—'),
              if (widget.teachersOnly)
                GridColumn<Employee>(
                  label: context.tr('teachers.subjects'),
                  flex: 2,
                  value: (e) => e.subjects.isEmpty ? '—' : e.subjects.join(', '),
                ),
              GridColumn<Employee>(label: context.tr('label.phone'), width: 130, value: (e) => e.phone ?? '—'),
              GridColumn<Employee>(
                label: context.tr('label.status'),
                width: 108,
                value: (e) => context.tr('status.${e.employmentStatus}'),
                cell: (e) => StatusBadge(status: e.employmentStatus, dense: true),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openForm(AuthContext? actor, {Employee? employee}) async {
    if (actor == null) return;
    final subjects = ref.read(subjectsProvider).valueOrNull ?? const <Subject>[];
    final saved = await showEdoraForm(
      context,
      title: employee == null
          ? context.tr(widget.teachersOnly ? 'teachers.new' : 'staff.new')
          : context.tr('action.edit'),
      fields: <FormFieldSpec>[
        FormFieldSpec(key: 'full_name', label: context.tr('label.name'), type: FieldType.text, required: true),
        FormFieldSpec(key: 'designation', label: context.tr('label.designation'), type: FieldType.text, required: true),
        FormFieldSpec(key: 'department', label: context.tr('label.department'), type: FieldType.text),
        FormFieldSpec(key: 'joining_date', label: context.tr('label.joiningDate'), type: FieldType.date),
        FormFieldSpec(
          key: 'gender',
          label: context.tr('label.gender'),
          type: FieldType.dropdown,
          options: <FormOption>[
            FormOption(value: 'male', label: context.tr('label.male')),
            FormOption(value: 'female', label: context.tr('label.female')),
          ],
        ),
        FormFieldSpec(key: 'dob', label: context.tr('label.dob'), type: FieldType.date),
        FormFieldSpec(key: 'phone', label: context.tr('label.phone'), type: FieldType.text),
        FormFieldSpec(key: 'email', label: context.tr('label.email'), type: FieldType.text),
        FormFieldSpec(key: 'qualification', label: context.tr('label.qualification'), type: FieldType.text),
        FormFieldSpec(key: 'basic_salary', label: context.tr('label.basicSalary'), type: FieldType.amount),
        FormFieldSpec(
          key: 'employment_status',
          label: context.tr('label.employmentStatus'),
          type: FieldType.dropdown,
          initialValue: employee?.employmentStatus ?? 'active',
          options: <FormOption>[
            for (final status in <String>['active', 'on_leave', 'resigned', 'terminated'])
              FormOption(value: status, label: context.tr('status.$status')),
          ],
        ),
        if (widget.teachersOnly)
          FormFieldSpec(
            key: 'subjects',
            label: context.tr('teachers.subjects'),
            type: FieldType.multiSelect,
            helper: context.tr('label.optional'),
            options: <FormOption>[for (final subject in subjects) FormOption(value: subject.id, label: subject.name)],
          ),
        FormFieldSpec(key: 'address', label: context.tr('label.address'), type: FieldType.multiline, fullWidth: true),
      ],
      initialValues: <String, Object?>{
        if (employee != null) ...<String, Object?>{
          'full_name': employee.fullName,
          'designation': employee.designation,
          'department': employee.department,
          'joining_date': employee.joiningDate,
          'gender': employee.gender,
          'dob': employee.dob,
          'phone': employee.phone,
          'email': employee.email,
          'qualification': employee.qualification,
          'basic_salary': employee.basicSalary,
          'employment_status': employee.employmentStatus,
        },
      },
      onSubmit: (values) async {
        try {
          final repository = ref.read(employeesRepositoryProvider);
          final type = _type;
          if (employee == null) {
            final id = await repository.create(
              actor,
              fullName: values['full_name'] as String? ?? '',
              designation: values['designation'] as String? ?? '',
              type: type,
              department: values['department'] as String?,
              joiningDate: values['joining_date'] as DateTime?,
              phone: values['phone'] as String?,
              email: values['email'] as String?,
              address: values['address'] as String?,
              qualification: values['qualification'] as String?,
              basicSalary: (values['basic_salary'] as double?) ?? 0,
              gender: values['gender'] as String?,
              dob: values['dob'] as DateTime?,
              employmentStatus: values['employment_status'] as String?,
            );
            final subjectIds = values['subjects'] as List<int>?;
            if (subjectIds != null && subjectIds.isNotEmpty) {
              await repository.setSubjects(actor, id, subjectIds);
            }
          } else {
            await repository.update(
              actor,
              employee.id,
              fullName: values['full_name'] as String? ?? '',
              designation: values['designation'] as String? ?? '',
              type: employee.type,
              department: values['department'] as String?,
              joiningDate: values['joining_date'] as DateTime?,
              phone: values['phone'] as String?,
              email: values['email'] as String?,
              address: values['address'] as String?,
              qualification: values['qualification'] as String?,
              basicSalary: (values['basic_salary'] as double?) ?? 0,
              gender: values['gender'] as String?,
              dob: values['dob'] as DateTime?,
              employmentStatus: values['employment_status'] as String?,
            );
            final subjectIds = values['subjects'] as List<int>?;
            if (subjectIds != null) {
              await repository.setSubjects(actor, employee.id, subjectIds);
            }
          }
          return null;
        } on AppException catch (error) {
          return error.messageKey;
        }
      },
    );
    if (saved) {
      _reload();
      bumpDataFrom(ref);
    }
  }

  Future<void> _salaryStructure(AuthContext? actor, Employee employee) async {
    if (actor == null) return;
    final existing = await ref.read(employeesRepositoryProvider).salaryStructure(employee.id);
    if (!mounted) return;
    final saved = await showEdoraForm(
      context,
      title: '${context.tr('label.salaryStructure')} — ${employee.fullName}',
      fields: <FormFieldSpec>[
        FormFieldSpec(key: 'basic', label: context.tr('label.basic'), type: FieldType.amount, initialValue: existing?.basic ?? employee.basicSalary),
        FormFieldSpec(key: 'house', label: context.tr('payroll.houseAllowance'), type: FieldType.amount, initialValue: existing?.houseAllowance ?? 0),
        FormFieldSpec(key: 'transport', label: context.tr('payroll.transportAllowance'), type: FieldType.amount, initialValue: existing?.transportAllowance ?? 0),
        FormFieldSpec(key: 'medical', label: context.tr('payroll.medicalAllowance'), type: FieldType.amount, initialValue: existing?.medicalAllowance ?? 0),
        FormFieldSpec(key: 'other', label: context.tr('payroll.otherAllowance'), type: FieldType.amount, initialValue: existing?.otherAllowance ?? 0),
        FormFieldSpec(key: 'tax', label: context.tr('payroll.tax'), type: FieldType.amount, initialValue: existing?.taxDeduction ?? 0),
        FormFieldSpec(key: 'pf', label: context.tr('payroll.providentFund'), type: FieldType.amount, initialValue: existing?.providentFund ?? 0),
        FormFieldSpec(key: 'other_deduction', label: context.tr('payroll.otherDeduction'), type: FieldType.amount, initialValue: existing?.otherDeduction ?? 0),
      ],
      onSubmit: (values) async {
        try {
          await ref.read(employeesRepositoryProvider).saveSalaryStructure(
            actor,
            SalaryStructure(
              employeeId: employee.id,
              basic: (values['basic'] as double?) ?? 0,
              houseAllowance: (values['house'] as double?) ?? 0,
              transportAllowance: (values['transport'] as double?) ?? 0,
              medicalAllowance: (values['medical'] as double?) ?? 0,
              otherAllowance: (values['other'] as double?) ?? 0,
              taxDeduction: (values['tax'] as double?) ?? 0,
              providentFund: (values['pf'] as double?) ?? 0,
              otherDeduction: (values['other_deduction'] as double?) ?? 0,
              employeeName: employee.fullName,
              designation: employee.designation,
            ),
          );
          return null;
        } on AppException catch (error) {
          return error.messageKey;
        }
      },
    );
    if (saved) {
      _reload();
      if (mounted) showToast(context, context.tr('action.save'));
    }
  }
}

/// Re-exported for the layout pickers in other modules.
typedef LookupReference = LookupOption;
