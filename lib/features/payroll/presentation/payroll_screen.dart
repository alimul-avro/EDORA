import '../../../core/theme/edora_colors.dart';
import '../../../core/utils/formatters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/providers.dart';
import '../../../core/repositories.dart';
import '../../../core/security/permissions.dart';
import '../../../core/services/pdf/pdf_service.dart';
import '../../../core/utils/app_exceptions.dart';
import '../../../shared/models/finance.dart';
import '../../../shared/widgets/edora_data_grid.dart';
import '../../../shared/widgets/edora_form_dialog.dart';
import '../../../shared/widgets/module_page.dart';
import '../../../shared/widgets/primitives.dart';
import '../../authentication/presentation/auth_providers.dart';

class PayrollScreen extends ConsumerStatefulWidget {
  const PayrollScreen({super.key});

  @override
  ConsumerState<PayrollScreen> createState() => _PayrollScreenState();
}

class _PayrollScreenState extends ConsumerState<PayrollScreen> {
  int? _selectedRun;

  @override
  Widget build(BuildContext context) {
    final actor = ref.watch(authControllerProvider);
    final canManage = actor?.can(Perm.payrollManage) ?? false;
    final revision = ref.watch(dataRevisionProvider);

    return ModulePage(
      title: context.tr('payroll.title'),
      subtitle: context.tr('payroll.subtitle'),
      actions: <Widget>[
        if (canManage)
          EdoraPrimaryButton(
            label: context.tr('payroll.generate'),
            icon: Icons.playlist_add_check,
            onPressed: () => _generate(actor),
          ),
      ],
      child: FutureBuilder<List<PayrollRun>>(
        key: ValueKey<int>(revision),
        future: ref.read(payrollRepositoryProvider).runs(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const LoadingState();
          if (snapshot.hasError) return ErrorState(message: describeError(context, snapshot.error!));
          final runs = snapshot.data ?? const <PayrollRun>[];
          if (runs.isEmpty) {
            return EmptyState(
              title: context.tr('payroll.empty'),
              message: context.tr('payroll.subtitle'),
              icon: Icons.request_quote_outlined,
            );
          }
          final selected = runs.where((r) => r.id == _selectedRun).firstOrNull ?? runs.first;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SizedBox(
                width: 250,
                child: ListView(
                  children: <Widget>[
                    for (final run in runs)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Material(
                          color: run.id == selected.id ? context.tokens.surfaceAlt : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          child: ListTile(
                            dense: true,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            title: Text(run.period, style: Theme.of(context).textTheme.bodyMedium),
                            subtitle: Text(
                              '${context.fmt.number(run.itemCount)} ${context.tr('payroll.employees')} · '
                              '${context.fmt.money(run.totalNet, decimals: 0)}',
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: context.tokens.mutedText),
                            ),
                            trailing: StatusBadge(status: run.status, dense: true),
                            onTap: () => setState(() => _selectedRun = run.id),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            '${context.tr('label.period')} ${selected.period}',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        if (canManage && selected.status != 'paid')
                          EdoraSecondaryButton(
                            label: context.tr('payroll.markPaid'),
                            icon: Icons.done_all,
                            onPressed: () async {
                              final confirmed = await showConfirmDialog(
                                context,
                                title: context.tr('payroll.markPaid'),
                                message: selected.period,
                              );
                              if (!confirmed || actor == null) return;
                              await ref.read(payrollRepositoryProvider).markRunPaid(actor, selected.id);
                              bumpDataFrom(ref);
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Expanded(child: _runItems(selected)),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _runItems(PayrollRun run) {
    return FutureBuilder<List<PayrollItem>>(
      key: ValueKey<String>('items-${run.id}-${ref.watch(dataRevisionProvider)}'),
      future: ref.read(payrollRepositoryProvider).items(run.id),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const LoadingState();
        final items = snapshot.data ?? const <PayrollItem>[];
        if (items.isEmpty) return EmptyState(title: context.tr('payroll.empty'));
        return EdoraDataGrid<PayrollItem>(
          rows: items,
          rowActions: (item) => <Widget>[
            IconButton(
              tooltip: context.tr('payroll.payslip'),
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 17),
              onPressed: () async {
                final service = PdfService(ref.read(settingsProvider));
                final bytes = await service.payslip(item);
                await service.printDocument(bytes: bytes, name: 'payslip-${item.employeeId}-${item.period}');
              },
            ),
          ],
          columns: <GridColumn<PayrollItem>>[
            GridColumn<PayrollItem>(
              label: context.tr('label.employee'),
              flex: 3,
              value: (i) => i.employeeName ?? '—',
              sortValue: (i) => i.employeeName ?? '',
            ),
            GridColumn<PayrollItem>(
              label: context.tr('label.basic'),
              width: 110,
              numeric: true,
              value: (i) => context.fmt.money(i.basic, withSymbol: false),
            ),
            GridColumn<PayrollItem>(
              label: context.tr('label.allowance'),
              width: 110,
              numeric: true,
              value: (i) => context.fmt.money(i.allowances, withSymbol: false),
            ),
            GridColumn<PayrollItem>(
              label: context.tr('label.deductions'),
              width: 110,
              numeric: true,
              value: (i) => context.fmt.money(i.deductions, withSymbol: false),
            ),
            GridColumn<PayrollItem>(
              label: context.tr('label.netPay'),
              width: 120,
              numeric: true,
              value: (i) => context.fmt.money(i.netPay, withSymbol: false),
              sortValue: (i) => i.netPay,
            ),
            GridColumn<PayrollItem>(
              label: context.tr('label.status'),
              width: 100,
              value: (i) => context.tr('status.${i.status}'),
              cell: (i) => StatusBadge(status: i.status == 'paid' ? 'paid' : 'pending', dense: true),
            ),
          ],
        );
      },
    );
  }

  Future<void> _generate(AuthContext? actor) async {
    if (actor == null) return;
    final now = DateTime.now();
    final saved = await showEdoraForm(
      context,
      title: context.tr('payroll.newRun'),
      fields: <FormFieldSpec>[
        FormFieldSpec(
          key: 'period',
          label: context.tr('payroll.period'),
          type: FieldType.text,
          required: true,
          initialValue: '${now.year}-${now.month.toString().padLeft(2, '0')}',
        ),
        FormFieldSpec(key: 'note', label: context.tr('label.notes'), type: FieldType.text),
      ],
      onSubmit: (values) async {
        try {
          await ref.read(payrollRepositoryProvider).generate(
                actor,
                period: values['period'] as String? ?? '',
                note: values['note'] as String?,
              );
          return null;
        } on AppException catch (error) {
          return error.messageKey;
        }
      },
    );
    if (saved) {
      bumpDataFrom(ref);
      if (mounted) showToast(context, context.tr('payroll.generated', <Object?>['—']));
    }
  }
}
