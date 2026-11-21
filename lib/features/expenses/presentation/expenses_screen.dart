import '../../../core/theme/edora_colors.dart';
import '../../../core/utils/formatters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/providers.dart';
import '../../../core/repositories.dart';
import '../../../core/security/permissions.dart';
import '../../../core/utils/app_exceptions.dart';
import '../../../shared/models/finance.dart';
import '../../../shared/widgets/edora_data_grid.dart';
import '../../../shared/widgets/edora_form_dialog.dart';
import '../../../shared/widgets/module_page.dart';
import '../../../shared/widgets/primitives.dart';
import '../../authentication/presentation/auth_providers.dart';

class ExpensesScreen extends ConsumerStatefulWidget {
  const ExpensesScreen({super.key});

  @override
  ConsumerState<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends ConsumerState<ExpensesScreen> {
  DateTime _from = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime _to = DateTime.now();

  Future<void> _reload() async => setState(() {});

  @override
  Widget build(BuildContext context) {
    final actor = ref.watch(authControllerProvider);
    final canManage = actor?.can(Perm.expensesManage) ?? false;
    final revision = ref.watch(dataRevisionProvider);

    return ModulePage(
      title: context.tr('expenses.title'),
      subtitle: context.tr('expenses.subtitle'),
      actions: <Widget>[
        EdoraSecondaryButton(
          label: context.tr('action.filter'),
          icon: Icons.date_range_outlined,
          onPressed: () async {
            final range = await showDateRangePicker(
              context: context,
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
              initialDateRange: DateTimeRange(start: _from, end: _to),
            );
            if (range != null) {
              setState(() {
                _from = range.start;
                _to = range.end;
              });
            }
          },
        ),
        if (canManage)
          EdoraPrimaryButton(
            label: context.tr('expenses.new'),
            icon: Icons.add,
            onPressed: () => _openForm(actor),
          ),
      ],
      toolbar: Row(
        children: <Widget>[
          Text(
            '${context.fmt.date(_from)} — ${context.fmt.date(_to)}',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(color: context.tokens.mutedText),
          ),
          const Spacer(),
          IconButton(onPressed: _reload, icon: const Icon(Icons.refresh, size: 18)),
        ],
      ),
      child: FutureBuilder<_ExpenseData>(
        key: ValueKey<String>('expenses-$revision-${_from.toIso8601String()}-${_to.toIso8601String()}'),
        future: _load(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const LoadingState();
          if (snapshot.hasError) return ErrorState(message: describeError(context, snapshot.error!), onRetry: _reload);
          final data = snapshot.data;
          if (data == null) return const SizedBox();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: <Widget>[
                  MetricCard(
                    label: context.tr('expenses.thisMonth'),
                    value: context.fmt.money(data.total),
                    icon: Icons.receipt_long_outlined,
                    accent: EdoraColors.warning,
                    compact: true,
                  ),
                  for (final row in data.byCategory.take(3))
                    MetricCard(
                      label: '${row['category_name']}',
                      value: context.fmt.money(double.tryParse('${row['total']}') ?? 0, decimals: 0),
                      compact: true,
                      accent: EdoraColors.information,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: data.rows.isEmpty
                    ? EmptyState(title: context.tr('expenses.empty'), icon: Icons.receipt_long_outlined)
                    : EdoraDataGrid<Expense>(
                        rows: data.rows,
                        rowActions: (expense) => <Widget>[
                          if (canManage)
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 16),
                              onPressed: () => _openForm(actor, expense: expense),
                            ),
                          if (actor?.can(Perm.recordsDelete) ?? false)
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 16),
                              onPressed: () async {
                                final confirmed = await showConfirmDialog(
                                  context,
                                  title: context.tr('misc.confirmDeleteTitle'),
                                  message: context.tr('misc.confirmDelete'),
                                  destructive: true,
                                );
                                if (!confirmed || actor == null) return;
                                await ref.read(expensesRepositoryProvider).delete(actor, expense.id);
                                bumpDataFrom(ref);
                              },
                            ),
                        ],
                        columns: <GridColumn<Expense>>[
                          GridColumn<Expense>(
                            label: context.tr('label.date'),
                            width: 110,
                            value: (e) => context.fmt.date(e.expenseDate),
                            sortValue: (e) => e.expenseDate,
                          ),
                          GridColumn<Expense>(
                            label: context.tr('label.title'),
                            flex: 3,
                            value: (e) => e.title,
                            sortValue: (e) => e.title,
                          ),
                          GridColumn<Expense>(label: context.tr('label.category'), width: 150, value: (e) => e.categoryName ?? '—'),
                          GridColumn<Expense>(label: context.tr('label.method'), width: 120, value: (e) => context.tr('method.${e.paymentMethod}')),
                          GridColumn<Expense>(
                            label: context.tr('label.amount'),
                            width: 130,
                            numeric: true,
                            value: (e) => context.fmt.money(e.amount, withSymbol: false),
                            sortValue: (e) => e.amount,
                          ),
                        ],
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<_ExpenseData> _load() async {
    final repository = ref.read(expensesRepositoryProvider);
    final rows = await repository.list(from: _from, to: _to);
    final total = await repository.totalBetween(_from, _to);
    final byCategory = await repository.byCategory(_from, _to);
    return _ExpenseData(rows: rows, total: total, byCategory: byCategory);
  }

  Future<void> _openForm(AuthContext? actor, {Expense? expense}) async {
    if (actor == null) return;
    final categories = await ref.read(expensesRepositoryProvider).categories();
    if (!mounted) return;
    final saved = await showEdoraForm(
      context,
      title: context.tr('expenses.new'),
      fields: <FormFieldSpec>[
        FormFieldSpec(key: 'title', label: context.tr('label.title'), type: FieldType.text, required: true),
        FormFieldSpec(key: 'amount', label: context.tr('label.amount'), type: FieldType.amount, required: true),
        FormFieldSpec(key: 'date', label: context.tr('label.date'), type: FieldType.date, initialValue: DateTime.now()),
        FormFieldSpec(
          key: 'category',
          label: context.tr('label.category'),
          type: FieldType.dropdown,
          options: <FormOption>[for (final c in categories) FormOption(value: c.id, label: c.name)],
        ),
        FormFieldSpec(
          key: 'method',
          label: context.tr('label.method'),
          type: FieldType.dropdown,
          initialValue: PaymentMethods.cash,
          options: <FormOption>[
            for (final method in PaymentMethods.all) FormOption(value: method, label: context.tr('method.$method')),
          ],
        ),
        FormFieldSpec(key: 'description', label: context.tr('label.description'), type: FieldType.multiline, fullWidth: true),
      ],
      initialValues: <String, Object?>{
        if (expense != null) ...<String, Object?>{
          'title': expense.title,
          'amount': expense.amount,
          'date': expense.expenseDate,
          'category': expense.categoryId,
          'method': expense.paymentMethod,
          'description': expense.description,
        },
      },
      onSubmit: (values) async {
        try {
          final repository = ref.read(expensesRepositoryProvider);
          if (expense == null) {
            await repository.create(
              actor,
              title: values['title'] as String? ?? '',
              amount: (values['amount'] as double?) ?? 0,
              expenseDate: values['date'] as DateTime? ?? DateTime.now(),
              paymentMethod: values['method'] as String? ?? PaymentMethods.cash,
              categoryId: values['category'] as int?,
              description: values['description'] as String?,
            );
          } else {
            await repository.update(
              actor,
              expense.id,
              title: values['title'] as String? ?? '',
              amount: (values['amount'] as double?) ?? 0,
              expenseDate: values['date'] as DateTime? ?? DateTime.now(),
              paymentMethod: values['method'] as String? ?? PaymentMethods.cash,
              categoryId: values['category'] as int?,
              description: values['description'] as String?,
            );
          }
          return null;
        } on AppException catch (error) {
          return error.messageKey;
        }
      },
    );
    if (saved) bumpDataFrom(ref);
  }
}

class _ExpenseData {
  const _ExpenseData({required this.rows, required this.total, required this.byCategory});

  final List<Expense> rows;
  final double total;
  final List<Map<String, Object?>> byCategory;
}
