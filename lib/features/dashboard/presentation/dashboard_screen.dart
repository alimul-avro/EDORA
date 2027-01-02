import '../../../core/utils/formatters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/security/permissions.dart';
import '../../../core/theme/edora_colors.dart';
import '../../../shared/models/dashboard.dart';
import '../../../shared/widgets/charts.dart';
import '../../../shared/widgets/module_page.dart';
import '../../../shared/widgets/primitives.dart';
import '../../authentication/presentation/auth_providers.dart';
import 'dashboard_providers.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(dashboardDataProvider);
    final actor = ref.watch(authControllerProvider);
    final fmt = context.fmt;
    final narrow = MediaQuery.sizeOf(context).width < 720;

    return ModulePage(
      title: greetingFor(context, actor?.fullName.split(' ').first ?? ''),
      subtitle: data.valueOrNull?.sessionName == null
          ? context.tr('dash.subtitle')
          : '${context.tr('dash.subtitle')} · ${data.valueOrNull!.sessionName}',
      actions: <Widget>[
        if (actor?.can(Perm.reportsView) ?? false)
          EdoraSecondaryButton(
            label: context.tr('dash.generateReport'),
            icon: Icons.insights_outlined,
            onPressed: () => context.go('/reports'),
          ),
        if (actor?.can(Perm.feesCollect) ?? false)
          EdoraPrimaryButton(
            label: context.tr('fees.collect'),
            icon: Icons.add_card,
            onPressed: () => context.go('/fees'),
          ),
      ],
      scrollable: true,
      child: AsyncContent<DashboardData>(
        value: data,
        onRetry: () => ref.invalidate(dashboardDataProvider),
        builder: (dashboard) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _kpiGrid(context, dashboard, narrow),
            const SizedBox(height: 14),
            if (narrow) ...<Widget>[
              _trendCard(context, dashboard),
              const SizedBox(height: 12),
              _classCard(context, dashboard),
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(flex: 3, child: _trendCard(context, dashboard)),
                  const SizedBox(width: 12),
                  Expanded(flex: 2, child: _classCard(context, dashboard)),
                ],
              ),
            const SizedBox(height: 14),
            if (narrow) ...<Widget>[
              _admissionsCard(context, dashboard),
              const SizedBox(height: 12),
              _examsCard(context, dashboard),
              const SizedBox(height: 12),
              _activityCard(context, dashboard),
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(child: _admissionsCard(context, dashboard)),
                  const SizedBox(width: 12),
                  Expanded(child: _examsCard(context, dashboard)),
                  const SizedBox(width: 12),
                  Expanded(child: _activityCard(context, dashboard)),
                ],
              ),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Icon(Icons.info_outline, size: 13, color: context.tokens.mutedText),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    context.tr('misc.offline'),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(color: context.tokens.mutedText),
                  ),
                ),
                Text(
                  fmt.dateTime(DateTime.now()),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(color: context.tokens.mutedText),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _kpiGrid(BuildContext context, DashboardData data, bool narrow) {
    final fmt = context.fmt;
    final cards = <Widget>[
      MetricCard(
        label: context.tr('dash.totalStudents'),
        value: fmt.number(data.totalStudents),
        icon: Icons.people_alt_outlined,
        caption: '${fmt.number(data.activeStudents)} ${context.tr('dash.activeStudents').toLowerCase()}',
        onTap: () => context.go('/students'),
      ),
      MetricCard(
        label: context.tr('dash.presentToday'),
        value: data.markedToday == 0 ? '—' : fmt.percent(data.attendanceRatio),
        icon: Icons.fact_check_outlined,
        accent: EdoraColors.accent,
        caption: '${fmt.number(data.markedToday)} ${context.tr('dash.marked').toLowerCase()}',
        onTap: () => context.go('/attendance'),
      ),
      MetricCard(
        label: context.tr('dash.collections'),
        value: fmt.money(data.collectedThisMonth, decimals: 0),
        icon: Icons.payments_outlined,
        accent: EdoraColors.information,
        caption: context.tr('label.thisMonth'),
        onTap: () => context.go('/fees'),
      ),
      MetricCard(
        label: context.tr('dash.outstanding'),
        value: fmt.money(data.outstandingTotal, decimals: 0),
        icon: Icons.account_balance_wallet_outlined,
        accent: EdoraColors.warning,
        caption: context.tr('fees.outstanding'),
        onTap: () => context.go('/fees'),
      ),
    ];
    if (narrow) {
      return Column(
        children: <Widget>[
          for (var i = 0; i < cards.length; i += 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(child: cards[i]),
                  const SizedBox(width: 10),
                  Expanded(child: i + 1 < cards.length ? cards[i + 1] : const SizedBox()),
                ],
              ),
            ),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (var i = 0; i < cards.length; i++) ...<Widget>[
          Expanded(child: cards[i]),
          if (i < cards.length - 1) const SizedBox(width: 10),
        ],
      ],
    );
  }

  Widget _trendCard(BuildContext context, DashboardData data) {
    return PanelCard(
      title: context.tr('dash.feeCollectionTrend'),
      actions: <Widget>[
        Text(
          context.fmt.money(
            data.collectionTrend.fold<double>(0, (sum, p) => sum + p.value),
            decimals: 0,
          ),
          style: Theme.of(context).textTheme.labelLarge,
        ),
      ],
      child: data.collectionTrend.isEmpty
          ? _emptyLine(context)
          : MiniLineChart(points: data.collectionTrend),
    );
  }

  Widget _classCard(BuildContext context, DashboardData data) {
    return PanelCard(
      title: context.tr('dash.classStrength'),
      child: data.classStrength.isEmpty ? _emptyLine(context) : BarChart(values: data.classStrength),
    );
  }

  Widget _emptyLine(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 30),
        child: Center(
          child: Text(
            context.tr('dash.noData'),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: context.tokens.mutedText),
          ),
        ),
      );

  Widget _admissionsCard(BuildContext context, DashboardData data) {
    return PanelCard(
      title: context.tr('dash.recentAdmissions'),
      actions: <Widget>[
        TextButton(
          onPressed: () => context.go('/students'),
          child: Text(context.tr('action.viewAll')),
        ),
      ],
      child: data.recentAdmissions.isEmpty
          ? _emptyLine(context)
          : Column(
              children: <Widget>[
                for (final student in data.recentAdmissions.take(5))
                  InkWell(
                    onTap: () => context.go('/students/${student.id}'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: <Widget>[
                          InitialsAvatar(name: student.fullName, size: 30),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(student.fullName, style: Theme.of(context).textTheme.bodyMedium),
                                Text(
                                  '${student.admissionNo} · ${student.classLabel}',
                                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                        color: context.tokens.mutedText,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          if (student.admissionDate != null)
                            Text(
                              context.fmt.date(student.admissionDate),
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: context.tokens.mutedText,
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

  Widget _examsCard(BuildContext context, DashboardData data) {
    return PanelCard(
      title: context.tr('dash.upcomingExams'),
      actions: <Widget>[
        TextButton(onPressed: () => context.go('/examinations'), child: Text(context.tr('action.viewAll'))),
      ],
      child: data.upcomingExams.isEmpty
          ? _emptyLine(context)
          : Column(
              children: <Widget>[
                for (final exam in data.upcomingExams.take(4))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: <Widget>[
                        AccentIcon(icon: Icons.assignment_outlined, color: EdoraColors.information),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(exam.name, style: Theme.of(context).textTheme.bodyMedium),
                              Text(
                                <String>[exam.className ?? context.tr('label.all'), if (exam.examTypeName?.isNotEmpty ?? false) exam.examTypeName!].join(' · '),
                                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                      color: context.tokens.mutedText,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        StatusBadge(status: exam.status, dense: true),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _activityCard(BuildContext context, DashboardData data) {
    return PanelCard(
      title: context.tr('dash.recentActivities'),
      child: data.recentActivities.isEmpty
          ? _emptyLine(context)
          : Column(
              children: <Widget>[
                for (final entry in data.recentActivities.take(6))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Container(
                          margin: const EdgeInsets.only(top: 5),
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(color: EdoraColors.secondary, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                entry.action.replaceAll('_', ' '),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              Text(
                                '${entry.username ?? ''} · ${context.fmt.dateTime(entry.createdAt)}',
                                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                      color: context.tokens.mutedText,
                                      fontSize: 10,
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
    );
  }
}
