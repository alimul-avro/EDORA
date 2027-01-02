import '../../../core/utils/formatters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/providers.dart';
import '../../../core/repositories.dart';
import '../../../core/security/permissions.dart';
import '../../../core/services/pdf/pdf_builder.dart';
import '../../../core/theme/edora_colors.dart';
import '../../../shared/models/finance.dart';
import '../../../shared/models/map_utils.dart';
import '../../../shared/models/people.dart';
import '../../../shared/widgets/module_page.dart';
import '../../../shared/widgets/primitives.dart';
import '../../authentication/presentation/auth_providers.dart';
import 'student_form.dart';

class StudentProfileScreen extends ConsumerStatefulWidget {
  const StudentProfileScreen({super.key, required this.studentId});

  final int studentId;

  @override
  ConsumerState<StudentProfileScreen> createState() => _StudentProfileScreenState();
}

class _StudentProfileScreenState extends ConsumerState<StudentProfileScreen> {
  late Future<_ProfileData> _future = _load();

  Future<_ProfileData> _load() async {
    final repository = ref.read(studentsRepositoryProvider);
    final student = await repository.byId(widget.studentId);
    final guardians = await repository.guardiansOf(widget.studentId);
    final history = await repository.academicHistory(widget.studentId);
    final invoices = await ref.read(feesRepositoryProvider).invoices(studentId: widget.studentId);
    final attendance = await ref.read(attendanceRepositoryProvider).studentHistory(widget.studentId);
    return _ProfileData(
      student: student,
      guardians: guardians,
      history: history,
      invoices: invoices,
      attendance: attendance,
    );
  }

  void _reload() => setState(() {
        _future = _load();
      });

  @override
  Widget build(BuildContext context) {
    ref.listen(dataRevisionProvider, (_, __) => _reload());
    final actor = ref.watch(authControllerProvider);
    return FutureBuilder<_ProfileData>(
      future: _future,
      builder: (context, snapshot) {
        final data = snapshot.data;
        if (snapshot.isFirstLoad) {
          return const Center(child: LoadingState());
        }
        if (data?.student == null) {
          return ModulePage(
            title: context.tr('students.profile'),
            child: EmptyState(
              title: context.tr('error.notFound'),
              action: EdoraSecondaryButton(
                label: context.tr('action.back'),
                icon: Icons.arrow_back,
                onPressed: () => context.go('/students'),
              ),
            ),
          );
        }
        final student = data!.student!;
        final fmt = context.fmt;
        final tokens = context.tokens;
        final canManage = actor?.can(Perm.studentsManage) ?? false;
        final narrow = MediaQuery.sizeOf(context).width < ModulePage.narrowBelow;
        final outstanding = Column(
          crossAxisAlignment: narrow ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          children: <Widget>[
            Text(context.tr('fees.outstanding'), style: Theme.of(context).textTheme.labelSmall),
            Text(
              fmt.money(data.outstanding),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: data.outstanding > 0 ? EdoraColors.error : EdoraColors.success,
                  ),
            ),
          ],
        );

        return DefaultTabController(
          length: 4,
          child: ModulePage(
            title: student.fullName,
            subtitle: '${student.studentUid} · ${student.admissionNo} · ${student.classLabel}',
            actions: <Widget>[
              EdoraSecondaryButton(
                label: context.tr('action.back'),
                icon: Icons.arrow_back,
                onPressed: () => context.go('/students'),
              ),
              if (canManage)
                EdoraSecondaryButton(
                  label: context.tr('action.edit'),
                  icon: Icons.edit_outlined,
                  onPressed: () async {
                    final saved = await showStudentForm(context, ref, student: student);
                    if (saved) _reload();
                  },
                ),
              if (canManage)
                EdoraPrimaryButton(
                  label: context.tr('fees.collect'),
                  icon: Icons.add_card,
                  onPressed: () => context.go('/fees'),
                ),
            ],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                EdoraCard(
                  child: Row(
                    children: <Widget>[
                      InitialsAvatar(name: student.fullName, size: 56),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                // On a phone the page's title right above is the name already.
                                if (!narrow) ...<Widget>[
                                  Flexible(child: Text(student.fullName, style: Theme.of(context).textTheme.titleLarge)),
                                  const SizedBox(width: 8),
                                ],
                                StatusBadge(status: student.status, dense: true),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              <String>[
                                if (student.fullNameBn != null) student.fullNameBn!,
                                '${context.tr('label.admissionDate')}: ${fmt.date(student.admissionDate)}',
                                if (student.phone != null) student.phone!,
                              ].join(' · '),
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: tokens.mutedText),
                            ),
                            if (narrow) ...<Widget>[const SizedBox(height: 6), outstanding],
                          ],
                        ),
                      ),
                      if (!narrow) outstanding,
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  labelStyle: Theme.of(context).textTheme.labelLarge,
                  tabs: <Widget>[
                    Tab(text: context.tr('label.details')),
                    Tab(text: context.tr('students.academicHistory')),
                    Tab(text: context.tr('nav.fees')),
                    Tab(text: context.tr('nav.attendance')),
                  ],
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: TabBarView(
                    children: <Widget>[
                      _details(context, data),
                      _history(context, data),
                      _fees(context, data),
                      _attendance(context, data),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _details(BuildContext context, _ProfileData data) {
    final student = data.student!;
    final fmt = context.fmt;
    final narrow = MediaQuery.sizeOf(context).width < ModulePage.narrowBelow;
    return SingleChildScrollView(
      child: Flex(
        direction: narrow ? Axis.vertical : Axis.horizontal,
        mainAxisSize: narrow ? MainAxisSize.min : MainAxisSize.max,
        crossAxisAlignment: narrow ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            flex: narrow ? 0 : 1,
            child: PanelCard(
              title: context.tr('students.personalInfo'),
              child: Column(
                children: <Widget>[
                  DetailRow(label: context.tr('label.name'), value: student.fullName),
                  DetailRow(label: context.tr('students.fullNameBn'), value: student.fullNameBn ?? '—'),
                  DetailRow(label: context.tr('label.gender'), value: student.gender == null ? '—' : context.tr('label.${student.gender}')),
                  DetailRow(label: context.tr('label.dob'), value: fmt.date(student.dob)),
                  DetailRow(label: context.tr('label.bloodGroup'), value: student.bloodGroup ?? '—'),
                  DetailRow(label: context.tr('label.religion'), value: student.religion ?? '—'),
                  DetailRow(label: context.tr('label.phone'), value: student.phone ?? '—'),
                  DetailRow(label: context.tr('label.email'), value: student.email ?? '—'),
                  DetailRow(label: context.tr('label.address'), value: student.address ?? '—'),
                  DetailRow(label: context.tr('label.previousSchool'), value: student.previousSchool ?? '—'),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12, height: 12),
          Expanded(
            flex: narrow ? 0 : 1,
            child: PanelCard(
              title: context.tr('students.guardianInfo'),
              child: data.guardians.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Text(
                        context.tr('guardians.empty'),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: context.tokens.mutedText),
                      ),
                    )
                  : Column(
                      children: <Widget>[
                        for (final guardian in data.guardians)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                InitialsAvatar(name: guardian.fullName, size: 34, accent: EdoraColors.information),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Row(
                                        children: <Widget>[
                                          Flexible(child: Text(guardian.fullName, style: Theme.of(context).textTheme.bodyMedium)),
                                          if (guardian.isEmergency) ...<Widget>[
                                            const SizedBox(width: 6),
                                            const Icon(Icons.emergency_outlined, size: 13, color: EdoraColors.error),
                                          ],
                                        ],
                                      ),
                                      Text(
                                        <String>[
                                          if (guardian.relation != null) guardian.relation!,
                                          if (guardian.phone != null) guardian.phone!,
                                          if (guardian.occupation != null) guardian.occupation!,
                                        ].join(' · '),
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
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _history(BuildContext context, _ProfileData data) {
    final fmt = context.fmt;
    if (data.history.isEmpty) {
      return EmptyState(title: context.tr('dash.noData'), icon: Icons.history);
    }
    return SingleChildScrollView(
      child: PanelCard(
        title: context.tr('students.academicHistory'),
        child: Column(
          children: <Widget>[
            for (final row in data.history)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: <Widget>[
                    AccentIcon(icon: Icons.timeline, color: EdoraColors.secondary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${asString(row['session_name'])} · ${asString(row['class_name'])}'
                        '${asStringOrNull(row['section_name']) == null ? '' : ' · ${asString(row['section_name'])}'}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                    Text(
                      context.tr('status.${asString(row['status'])}'),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(color: context.tokens.mutedText),
                    ),
                    const SizedBox(width: 10),
                    Text(fmt.date(asDate(row['enrolled_on'])), style: Theme.of(context).textTheme.labelSmall),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _fees(BuildContext context, _ProfileData data) {
    final fmt = context.fmt;
    if (data.invoices.isEmpty) return EmptyState(title: context.tr('fees.empty'), icon: Icons.receipt_long_outlined);
    return SingleChildScrollView(
      child: PanelCard(
        title: context.tr('fees.invoices'),
        child: Column(
          children: <Widget>[
            for (final invoice in data.invoices)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(invoice.title, style: Theme.of(context).textTheme.bodyMedium),
                          Text(
                            '${invoice.invoiceNo} · ${fmt.date(invoice.dueDate)}',
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: context.tokens.mutedText),
                          ),
                        ],
                      ),
                    ),
                    Text(fmt.money(invoice.payable), style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(width: 12),
                    StatusBadge(status: invoice.status, dense: true),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _attendance(BuildContext context, _ProfileData data) {
    final fmt = context.fmt;
    if (data.attendance.isEmpty) {
      return EmptyState(title: context.tr('dash.noData'), icon: Icons.fact_check_outlined);
    }
    return SingleChildScrollView(
      child: PanelCard(
        title: context.tr('attendance.summary'),
        child: Column(
          children: <Widget>[
            for (final row in data.attendance.take(30))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: <Widget>[
                    SizedBox(
                      width: 110,
                      child: Text(fmt.date(asDate(row['date'])), style: Theme.of(context).textTheme.bodySmall),
                    ),
                    StatusBadge(status: asString(row['status']), dense: true),
                    const Spacer(),
                    if (asStringOrNull(row['remarks']) != null)
                      Text(
                        asString(row['remarks']),
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: context.tokens.mutedText),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ProfileData {
  const _ProfileData({
    required this.student,
    required this.guardians,
    required this.history,
    required this.invoices,
    required this.attendance,
  });

  final Student? student;
  final List<Guardian> guardians;
  final List<Map<String, Object?>> history;
  final List<FeeInvoice> invoices;
  final List<Map<String, Object?>> attendance;

  double get outstanding => invoices.fold<double>(0, (sum, invoice) => sum + invoice.balance);
}

/// Exposed so the report centre can reuse the same A4 profile layout later.
Future<PdfBuilder> debugPdfBuilder(WidgetRef ref) async =>
    PdfBuilder(settings: ref.read(settingsProvider), fonts: await PdfFonts.load());
