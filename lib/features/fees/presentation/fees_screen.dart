import '../../../core/utils/formatters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/providers.dart';
import '../../../core/repositories.dart';
import '../../../core/security/permissions.dart';
import '../../../core/services/pdf/pdf_service.dart';
import '../../../core/utils/app_exceptions.dart';
import '../../../core/utils/ids.dart';
import '../../../shared/models/academic.dart';
import '../../../shared/models/finance.dart';
import '../../../shared/widgets/edora_data_grid.dart';
import '../../../shared/widgets/edora_form_dialog.dart';
import '../../../shared/widgets/module_page.dart';
import '../../../shared/widgets/primitives.dart';
import '../../academics/presentation/academics_providers.dart';
import '../../authentication/presentation/auth_providers.dart';
import '../data/fees_repository.dart';
import '../domain/fee_calculator.dart';

class FeesScreen extends ConsumerStatefulWidget {
  const FeesScreen({super.key});

  @override
  ConsumerState<FeesScreen> createState() => _FeesScreenState();
}

class _FeesScreenState extends ConsumerState<FeesScreen> {
  String _status = 'all';
  bool _all = false;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => bumpDataFrom(ref));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final actor = ref.watch(authControllerProvider);
    final canManage = actor?.can(Perm.feesManage) ?? false;
    final canCollect = actor?.can(Perm.feesCollect) ?? false;
    return DefaultTabController(
      length: 4,
      child: ModulePage(
        title: context.tr('fees.title'),
        subtitle: context.tr('fees.subtitle'),
        actions: <Widget>[
          if (canManage)
            EdoraSecondaryButton(
              label: context.tr('fees.generateInvoices'),
              icon: Icons.playlist_add,
              onPressed: () => _generateInvoices(actor),
            ),
          if (canManage)
            EdoraPrimaryButton(
              label: context.tr('fees.newStructure'),
              icon: Icons.add,
              onPressed: () => _newStructure(actor),
            ),
        ],
        toolbar: TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: <Widget>[
            Tab(text: context.tr('fees.invoices')),
            Tab(text: context.tr('fees.structures')),
            Tab(text: context.tr('fees.categories')),
            Tab(text: context.tr('fees.discounts')),
          ],
        ),
        child: TabBarView(
          children: <Widget>[
            _InvoiceTab(
              status: _status,
              search: _search,
              canCollect: canCollect,
              onStatus: (value) => setState(() => _status = value),
              onSearch: () => setState(() {}),
              all: _all,
              onShowAll: () => setState(() => _all = true),
            ),
            _StructureTab(canManage: canManage),
            _CategoryTab(canManage: canManage),
            _DiscountTab(canManage: canManage),
          ],
        ),
      ),
    );
  }

  Future<void> _newStructure(AuthContext? actor) async {
    if (actor == null) return;
    final session = await ref.read(currentSessionProvider.future);
    final classes = ref.read(classOptionsProvider).valueOrNull ?? const <LookupOption>[];
    final categories = await ref.read(feesRepositoryProvider).categories(onlyActive: true);
    if (session == null || !mounted) {
      if (mounted) showToast(context, context.tr('error.sessionRequired'), error: true);
      return;
    }
    final saved = await showEdoraForm(
      context,
      title: context.tr('fees.newStructure'),
      fields: <FormFieldSpec>[
        FormFieldSpec(
          key: 'class_id',
          label: context.tr('label.class'),
          type: FieldType.dropdown,
          required: true,
          options: <FormOption>[for (final c in classes) FormOption(value: c.id, label: c.label)],
        ),
        FormFieldSpec(
          key: 'category',
          label: context.tr('label.category'),
          type: FieldType.dropdown,
          required: true,
          options: <FormOption>[for (final c in categories) FormOption(value: c.id, label: c.name)],
        ),
        FormFieldSpec(key: 'amount', label: context.tr('label.amount'), type: FieldType.amount, required: true),
        FormFieldSpec(key: 'due_day', label: context.tr('label.dueDate'), type: FieldType.integer, initialValue: 10),
      ],
      onSubmit: (values) async {
        try {
          await ref.read(feesRepositoryProvider).saveStructure(
                actor,
                sessionId: session.id,
                classId: values['class_id'] as int? ?? 0,
                categoryId: values['category'] as int? ?? 0,
                amount: (values['amount'] as double?) ?? 0,
                dueDay: values['due_day'] as int? ?? 10,
              );
          return null;
        } on AppException catch (error) {
          return error.messageKey;
        }
      },
    );
    if (saved) bumpDataFrom(ref);
  }

  Future<void> _generateInvoices(AuthContext? actor) async {
    if (actor == null) return;
    final session = await ref.read(currentSessionProvider.future);
    final classes = ref.read(classOptionsProvider).valueOrNull ?? const <LookupOption>[];
    final sections = ref.read(sectionOptionsProvider).valueOrNull ?? const <LookupOption>[];
    final categories = await ref.read(feesRepositoryProvider).categories(onlyActive: true);
    final structures = session == null ? const <FeeStructure>[] : await ref.read(feesRepositoryProvider).structures(session.id);
    if (session == null || !mounted) return;
    final saved = await showEdoraForm(
      context,
      title: context.tr('fees.generateInvoices'),
      description: context.tr('fees.generateHint'),
      submitLabel: context.tr('action.generate'),
      fields: <FormFieldSpec>[
        FormFieldSpec(
          key: 'class_id',
          label: context.tr('label.class'),
          type: FieldType.dropdown,
          required: true,
          options: <FormOption>[for (final c in classes) FormOption(value: c.id, label: c.label)],
        ),
        FormFieldSpec(
          key: 'section',
          label: context.tr('label.section'),
          type: FieldType.dropdown,
          options: <FormOption>[for (final s in sections) FormOption(value: s.id, label: s.label)],
        ),
        FormFieldSpec(
          key: 'category',
          label: context.tr('label.category'),
          type: FieldType.dropdown,
          required: true,
          options: <FormOption>[
            for (final category in categories)
              if (structures.any((s) => s.categoryId == category.id))
                FormOption(value: category.id, label: category.name),
          ],
        ),
        FormFieldSpec(
          key: 'period',
          label: context.tr('fees.periodLabel'),
          type: FieldType.text,
          required: true,
          initialValue: FeeCalculator.periodLabel(StatusCodes.monthly, DateTime.now()),
        ),
        FormFieldSpec(key: 'due', label: context.tr('label.dueDate'), type: FieldType.date, initialValue: DateTime.now()),
      ],
      onSubmit: (values) async {
        try {
          final outcome = await ref.read(feesRepositoryProvider).generateInvoices(
                actor,
                sessionId: session.id,
                classId: values['class_id'] as int? ?? 0,
                categoryId: values['category'] as int? ?? 0,
                periodLabel: values['period'] as String? ?? '',
                dueDate: values['due'] as DateTime? ?? DateTime.now(),
                sectionId: values['section'] as int?,
              );
          _lastOutcome = outcome;
          return null;
        } on AppException catch (error) {
          return error.messageKey;
        }
      },
    );
    if (saved) {
      bumpDataFrom(ref);
      if (mounted) {
        showToast(
          context,
          context.tr('fees.generated', <Object?>[
            _lastOutcome?.created ?? 0,
            _lastOutcome?.skipped ?? 0,
          ]),
        );
      }
    }
  }

  static InvoiceGenerationOutcome? _lastOutcome;
}

class _InvoiceTab extends ConsumerWidget {
  const _InvoiceTab({
    required this.status,
    required this.search,
    required this.canCollect,
    required this.onStatus,
    required this.onSearch,
    required this.all,
    required this.onShowAll,
  });

  final String status;
  final TextEditingController search;
  final bool canCollect;
  final ValueChanged<String> onStatus;
  final VoidCallback onSearch;
  final bool all;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(dataRevisionProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            ToolbarField(width: 260, child: EdoraSearchBar(controller: search, hint: context.tr('action.search'), onChanged: (_) => onSearch())),
            for (final value in <String>['all', 'due', 'partial', 'paid'])
              ChoiceChip(
                label: Text(value == 'all' ? context.tr('label.all') : context.tr('status.$value')),
                selected: status == value,
                onSelected: (_) => onStatus(value),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Expanded(
          child: FutureBuilder<(List<FeeInvoice>, int)>(
            future: _load(ref.read(feesRepositoryProvider)),
            builder: (context, snapshot) {
              if (snapshot.isFirstLoad) return const LoadingState();
              if (snapshot.hasError) {
                return ErrorState(message: describeError(context, snapshot.error!));
              }
              final (rows, total) = snapshot.data ?? (const <FeeInvoice>[], 0);
              if (rows.isEmpty) return EmptyState(title: context.tr('fees.empty'), icon: Icons.receipt_long_outlined);
              final grid = EdoraDataGrid<FeeInvoice>(
                cardTitle: 1,
                rows: rows,
                rowActions: (invoice) => <Widget>[
                  if (canCollect && !invoice.isFullyPaid)
                    IconButton(
                      tooltip: context.tr('fees.collect'),
                      icon: const Icon(Icons.add_card, size: 17),
                      onPressed: () => _collect(context, ref, invoice),
                    ),
                  IconButton(
                    tooltip: context.tr('fees.invoice'),
                    icon: const Icon(Icons.description_outlined, size: 16),
                    onPressed: () => _printInvoice(context, ref, invoice),
                  ),
                ],
                columns: <GridColumn<FeeInvoice>>[
                  GridColumn<FeeInvoice>(
                    label: context.tr('label.invoiceNo'),
                    width: 130,
                    value: (i) => i.invoiceNo,
                    sortValue: (i) => i.invoiceNo,
                  ),
                  GridColumn<FeeInvoice>(
                    label: context.tr('label.student'),
                    flex: 3,
                    value: (i) => i.studentName ?? '—',
                    sortValue: (i) => i.studentName ?? '',
                  ),
                  GridColumn<FeeInvoice>(label: context.tr('fees.periodLabel'), width: 110, value: (i) => i.periodLabel ?? '—'),
                  GridColumn<FeeInvoice>(
                    label: context.tr('label.amount'),
                    width: 110,
                    numeric: true,
                    value: (i) => context.fmt.money(i.payable, withSymbol: false),
                    sortValue: (i) => i.payable,
                  ),
                  GridColumn<FeeInvoice>(
                    label: context.tr('label.balance'),
                    width: 110,
                    numeric: true,
                    value: (i) => context.fmt.money(i.balance, withSymbol: false),
                    sortValue: (i) => i.balance,
                  ),
                  GridColumn<FeeInvoice>(
                    label: context.tr('label.status'),
                    width: 100,
                    value: (i) => context.tr('status.${i.status}'),
                    cell: (i) => StatusBadge(status: i.status, dense: true),
                  ),
                ],
              );
              return Column(
                children: <Widget>[
                  Expanded(child: grid),
                  ListFooter(shown: rows.length, total: total, onShowAll: onShowAll),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Future<(List<FeeInvoice>, int)> _load(FeesRepository repository) async {
    final text = search.text;
    final rows = await repository.invoices(status: status, search: text, limit: all ? -1 : ListFooter.firstRows);
    final total = rows.length < ListFooter.firstRows ? rows.length : await repository.countInvoices(status: status, search: text);
    return (rows, total);
  }

  Future<void> _collect(BuildContext context, WidgetRef ref, FeeInvoice invoice) async {
    final actor = ref.read(authControllerProvider);
    if (actor == null) return;
    final token = Ids.uuid();
    final saved = await showEdoraForm(
      context,
      title: context.tr('fees.collectFor', <Object?>[invoice.studentName ?? '']),
      description: '${invoice.title} · ${context.tr('label.balance')} ${context.fmt.money(invoice.balance)}',
      submitLabel: context.tr('fees.collect'),
      fields: <FormFieldSpec>[
        FormFieldSpec(
          key: 'amount',
          label: context.tr('label.amount'),
          type: FieldType.amount,
          required: true,
          initialValue: invoice.balance,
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
        FormFieldSpec(key: 'paid_on', label: context.tr('label.date'), type: FieldType.date, initialValue: DateTime.now()),
        FormFieldSpec(key: 'reference', label: context.tr('label.reference'), type: FieldType.text),
        FormFieldSpec(key: 'note', label: context.tr('label.notes'), type: FieldType.text),
      ],
      onSubmit: (values) async {
        try {
          final payment = await ref.read(feesRepositoryProvider).collectPayment(
                actor,
                invoiceId: invoice.id,
                amount: (values['amount'] as double?) ?? 0,
                method: values['method'] as String? ?? PaymentMethods.cash,
                paidOn: values['paid_on'] as DateTime? ?? DateTime.now(),
                clientToken: token,
                reference: values['reference'] as String?,
                note: values['note'] as String?,
              );
          _lastPayment = payment;
          return null;
        } on AppException catch (error) {
          return error.messageKey;
        }
      },
    );
    if (saved) {
      ref.read(dataRevisionProvider.notifier).state++;
      if (context.mounted) {
        showToast(context, context.tr('fees.paymentSaved'));
        final payment = _lastPayment;
        if (payment != null) {
          final updated = await ref.read(feesRepositoryProvider).invoiceById(invoice.id);
          if (updated != null && context.mounted) {
            final service = PdfService(ref.read(settingsProvider));
            final bytes = await service.receipt(payment: payment, invoice: updated);
            await service.printDocument(bytes: bytes, name: 'receipt-${payment.receiptNo}');
          }
        }
      }
    }
  }

  static FeePayment? _lastPayment;

  Future<void> _printInvoice(BuildContext context, WidgetRef ref, FeeInvoice invoice) async {
    final session = ref.read(currentSessionProvider).valueOrNull;
    final service = PdfService(ref.read(settingsProvider));
    final bytes = await service.invoice(invoice: invoice, sessionName: session?.name ?? '');
    await service.printDocument(bytes: bytes, name: 'invoice-${invoice.invoiceNo}');
  }
}

class _StructureTab extends ConsumerWidget {
  const _StructureTab({required this.canManage});

  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(currentSessionProvider).valueOrNull;
    ref.watch(dataRevisionProvider);
    if (session == null) return EmptyState(title: context.tr('error.sessionRequired'));
    return FutureBuilder<List<FeeStructure>>(
      future: ref.read(feesRepositoryProvider).structures(session.id),
      builder: (context, snapshot) {
        if (snapshot.isFirstLoad) return const LoadingState();
        final rows = snapshot.data ?? const <FeeStructure>[];
        if (rows.isEmpty) return EmptyState(title: context.tr('fees.newStructure'), icon: Icons.price_change_outlined);
        return EdoraDataGrid<FeeStructure>(
          rows: rows,
          columns: <GridColumn<FeeStructure>>[
            GridColumn<FeeStructure>(label: context.tr('label.class'), flex: 2, value: (s) => s.className ?? '—'),
            GridColumn<FeeStructure>(label: context.tr('label.category'), flex: 2, value: (s) => s.categoryName ?? '—'),
            GridColumn<FeeStructure>(
              label: context.tr('label.amount'),
              width: 130,
              numeric: true,
              value: (s) => context.fmt.money(s.amount, withSymbol: false),
              sortValue: (s) => s.amount,
            ),
            GridColumn<FeeStructure>(label: context.tr('label.frequency'), width: 120, value: (s) => context.tr('freq.${s.frequency}')),
            GridColumn<FeeStructure>(label: context.tr('label.dueDate'), width: 90, value: (s) => context.fmt.number(s.dueDay)),
          ],
        );
      },
    );
  }
}

class _CategoryTab extends ConsumerWidget {
  const _CategoryTab({required this.canManage});

  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(dataRevisionProvider);
    return FutureBuilder<List<FeeCategory>>(
      future: ref.read(feesRepositoryProvider).categories(),
      builder: (context, snapshot) {
        if (snapshot.isFirstLoad) return const LoadingState();
        final rows = snapshot.data ?? const <FeeCategory>[];
        return EdoraDataGrid<FeeCategory>(
          rows: rows,
          columns: <GridColumn<FeeCategory>>[
            GridColumn<FeeCategory>(label: context.tr('label.category'), flex: 2, value: (c) => c.name),
            GridColumn<FeeCategory>(label: context.tr('label.frequency'), width: 130, value: (c) => context.tr('freq.${c.frequency}')),
            GridColumn<FeeCategory>(label: context.tr('label.description'), flex: 3, value: (c) => c.description ?? '—'),
            GridColumn<FeeCategory>(
              label: context.tr('label.status'),
              width: 100,
              value: (c) => context.tr(c.isActive ? 'status.active' : 'status.inactive'),
              cell: (c) => StatusBadge(status: c.isActive ? 'active' : 'inactive', dense: true),
            ),
          ],
        );
      },
    );
  }
}

class _DiscountTab extends ConsumerWidget {
  const _DiscountTab({required this.canManage});

  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(dataRevisionProvider);
    return FutureBuilder<List<FeeDiscount>>(
      future: ref.read(feesRepositoryProvider).discounts(),
      builder: (context, snapshot) {
        if (snapshot.isFirstLoad) return const LoadingState();
        final rows = snapshot.data ?? const <FeeDiscount>[];
        if (rows.isEmpty) return EmptyState(title: context.tr('fees.discounts'), icon: Icons.percent);
        return EdoraDataGrid<FeeDiscount>(
          rows: rows,
          columns: <GridColumn<FeeDiscount>>[
            GridColumn<FeeDiscount>(label: context.tr('label.student'), flex: 2, value: (d) => d.studentName ?? '—'),
            GridColumn<FeeDiscount>(label: context.tr('label.category'), width: 150, value: (d) => d.categoryName ?? context.tr('label.all')),
            GridColumn<FeeDiscount>(
              label: context.tr('fees.discountValue'),
              width: 110,
              numeric: true,
              value: (d) => d.discountType == 'percent'
                  ? context.fmt.percent(d.value / 100)
                  : context.fmt.money(d.value, withSymbol: false),
            ),
            GridColumn<FeeDiscount>(label: context.tr('label.remarks'), flex: 3, value: (d) => d.reason ?? '—'),
            GridColumn<FeeDiscount>(
              label: context.tr('label.status'),
              width: 90,
              value: (d) => context.tr(d.isActive ? 'status.active' : 'status.inactive'),
            ),
          ],
        );
      },
    );
  }
}
