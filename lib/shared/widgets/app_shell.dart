import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/providers.dart';
import '../../core/app_version.dart';
import '../../core/security/permissions.dart';
import '../../core/theme/edora_colors.dart';
import '../../features/academics/presentation/academics_providers.dart';
import '../../features/authentication/presentation/auth_providers.dart';
import '../../features/authentication/presentation/password_dialog.dart';
import '../../shared/models/academic.dart';
import '../../features/authentication/data/auth_repository.dart';
import 'edora_logo.dart';
import 'primitives.dart';
import 'quick_search_dialog.dart';

class NavEntry {
  const NavEntry({
    required this.labelKey,
    required this.icon,
    required this.path,
    required this.permission,
  });

  final String labelKey;
  final IconData icon;
  final String path;
  final String permission;
}

class NavGroup {
  const NavGroup({required this.labelKey, required this.entries});

  final String labelKey;
  final List<NavEntry> entries;
}

const List<NavGroup> kNavigation = <NavGroup>[
  NavGroup(labelKey: 'nav.home', entries: <NavEntry>[
    NavEntry(labelKey: 'nav.dashboard', icon: Icons.dashboard_outlined, path: '/dashboard', permission: Perm.dashboardView),
  ]),
  NavGroup(labelKey: 'nav.people', entries: <NavEntry>[
    NavEntry(labelKey: 'nav.students', icon: Icons.people_alt_outlined, path: '/students', permission: Perm.studentsView),
    NavEntry(labelKey: 'nav.admissions', icon: Icons.how_to_reg_outlined, path: '/admissions', permission: Perm.admissionsView),
    NavEntry(labelKey: 'nav.guardians', icon: Icons.family_restroom_outlined, path: '/guardians', permission: Perm.guardiansView),
    NavEntry(labelKey: 'nav.teachers', icon: Icons.school_outlined, path: '/teachers', permission: Perm.employeesView),
    NavEntry(labelKey: 'nav.staff', icon: Icons.badge_outlined, path: '/staff', permission: Perm.employeesView),
  ]),
  NavGroup(labelKey: 'nav.academicGroup', entries: <NavEntry>[
    NavEntry(labelKey: 'nav.academics', icon: Icons.account_balance_outlined, path: '/academics', permission: Perm.academicsView),
    NavEntry(labelKey: 'nav.attendance', icon: Icons.fact_check_outlined, path: '/attendance', permission: Perm.attendanceView),
    NavEntry(labelKey: 'nav.examinations', icon: Icons.assignment_outlined, path: '/examinations', permission: Perm.examsView),
    NavEntry(labelKey: 'nav.results', icon: Icons.workspace_premium_outlined, path: '/results', permission: Perm.resultsView),
    NavEntry(labelKey: 'nav.timetable', icon: Icons.calendar_month_outlined, path: '/timetable', permission: Perm.timetableView),
  ]),
  NavGroup(labelKey: 'nav.financeGroup', entries: <NavEntry>[
    NavEntry(labelKey: 'nav.fees', icon: Icons.payments_outlined, path: '/fees', permission: Perm.feesView),
    NavEntry(labelKey: 'nav.expenses', icon: Icons.receipt_long_outlined, path: '/expenses', permission: Perm.expensesView),
    NavEntry(labelKey: 'nav.payroll', icon: Icons.request_quote_outlined, path: '/payroll', permission: Perm.payrollView),
  ]),
  NavGroup(labelKey: 'nav.systemGroup', entries: <NavEntry>[
    NavEntry(labelKey: 'nav.notices', icon: Icons.campaign_outlined, path: '/notices', permission: Perm.noticesView),
    NavEntry(labelKey: 'nav.reports', icon: Icons.bar_chart_outlined, path: '/reports', permission: Perm.reportsView),
    NavEntry(labelKey: 'nav.backup', icon: Icons.cloud_upload_outlined, path: '/backup', permission: Perm.backupManage),
    NavEntry(labelKey: 'nav.settings', icon: Icons.settings_outlined, path: '/settings', permission: Perm.settingsManage),
  ]),
];

/// Adaptive product shell: navy sidebar on desktop, bottom navigation with a
/// "More" sheet on mobile. Navigation is filtered by the role's permissions.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actor = ref.watch(authControllerProvider);
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 900;
    final visibleGroups = <NavGroup>[
      for (final group in kNavigation)
        NavGroup(
          labelKey: group.labelKey,
          entries: group.entries.where((entry) => actor?.can(entry.permission) ?? false).toList(growable: false),
        ),
    ].where((group) => group.entries.isNotEmpty).toList(growable: false);

    final content = Column(
      children: <Widget>[
        _TopBar(location: location),
        Expanded(child: child),
      ],
    );

    if (isDesktop) {
      return Scaffold(
        body: Row(
          children: <Widget>[
            _Sidebar(location: location, groups: visibleGroups),
            const VerticalDivider(width: 1),
            Expanded(child: content),
          ],
        ),
      );
    }

    final bottomEntries = <NavEntry>[
      for (final group in visibleGroups)
        for (final entry in group.entries)
          if (const <String>['/dashboard', '/students', '/attendance', '/fees'].contains(entry.path)) entry,
    ];
    // The Back key goes to the first screen before it closes the app.
    final home = visibleGroups.firstOrNull?.entries.first.path ?? location;
    return PopScope(
      canPop: location == home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go(home);
      },
      child: Scaffold(
        body: content,
        bottomNavigationBar: NavigationBar(
          selectedIndex: _bottomIndex(bottomEntries),
          onDestinationSelected: (index) {
            if (index == bottomEntries.length) {
              _showMoreSheet(context, visibleGroups);
            } else {
              context.go(bottomEntries[index].path);
            }
          },
          destinations: <Widget>[
            for (final entry in bottomEntries)
              NavigationDestination(
                icon: Icon(entry.icon),
                selectedIcon: Icon(entry.icon, color: EdoraColors.secondary),
                label: context.tr(entry.labelKey),
              ),
            NavigationDestination(
              icon: const Icon(Icons.menu),
              selectedIcon: const Icon(Icons.menu, color: EdoraColors.secondary),
              label: context.tr('nav.more'),
            ),
          ],
        ),
      ),
    );
  }

  int _bottomIndex(List<NavEntry> entries) {
    for (var i = 0; i < entries.length; i++) {
      if (location.startsWith(entries[i].path)) return i;
    }
    return entries.length; // Every other screen is opened from "More".
  }

  void _showMoreSheet(BuildContext context, List<NavGroup> groups) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(color: sheetContext.tokens.border, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                for (final group in groups) ...<Widget>[
                  Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 6),
                    child: Text(
                      sheetContext.tr(group.labelKey).toUpperCase(),
                      style: Theme.of(sheetContext).textTheme.labelSmall?.copyWith(
                            color: sheetContext.tokens.mutedText,
                            letterSpacing: 1,
                          ),
                    ),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final entry in group.entries)
                        InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () {
                            Navigator.pop(sheetContext);
                            context.go(entry.path);
                          },
                          child: Container(
                            width: 104,
                            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                            decoration: BoxDecoration(
                              border: Border.all(color: sheetContext.tokens.border),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Column(
                              children: <Widget>[
                                Icon(entry.icon, size: 20, color: EdoraColors.secondary),
                                const SizedBox(height: 6),
                                Text(
                                  sheetContext.tr(entry.labelKey),
                                  textAlign: TextAlign.center,
                                  style: Theme.of(sheetContext).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Sidebar extends ConsumerWidget {
  const _Sidebar({required this.location, required this.groups});

  final String location;
  final List<NavGroup> groups;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    return Container(
      width: 244,
      color: EdoraColors.sidebar,
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
            child: EdoraLogo(size: 34, onDark: true),
          ),
          Container(height: 1, color: Colors.white.withValues(alpha: 0.08)),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
              children: <Widget>[
                for (final group in groups) ...<Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 12, 10, 6),
                    child: Text(
                      context.tr(group.labelKey).toUpperCase(),
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 9.5,
                        letterSpacing: 1.1,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF7C8CA6),
                      ),
                    ),
                  ),
                  for (final entry in group.entries)
                    _SidebarItem(
                      entry: entry,
                      selected: location.startsWith(entry.path) &&
                          (entry.path != '/dashboard' || location == '/dashboard'),
                    ),
                ],
              ],
            ),
          ),
          Container(height: 1, color: Colors.white.withValues(alpha: 0.08)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: <Widget>[
                Icon(
                  settings.themeMode == ThemeMode.dark ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
                  size: 16,
                  color: const Color(0xFFB9C6DA),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.tr('settings.themeMode'),
                    style: const TextStyle(fontFamily: 'Inter', fontSize: 12, color: Color(0xFFB9C6DA)),
                  ),
                ),
                Transform.scale(
                  scale: 0.72,
                  child: Switch(
                    value: settings.themeMode == ThemeMode.dark,
                    onChanged: (value) => ref.read(settingsProvider.notifier).updateThemeMode(
                          value ? ThemeMode.dark : ThemeMode.light,
                        ),
                    activeColor: EdoraColors.secondary,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
            child: Row(
              children: <Widget>[
                const Text(
                  'EDORA v$kAppVersion',
                  style: TextStyle(fontFamily: 'Inter', fontSize: 9.5, color: Color(0xFF66788F)),
                ),
                const Spacer(),
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(color: EdoraColors.accent, shape: BoxShape.circle),
                ),
                const SizedBox(width: 5),
                const Text(
                  'local',
                  style: TextStyle(fontFamily: 'Inter', fontSize: 9.5, color: Color(0xFF66788F)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({required this.entry, required this.selected});

  final NavEntry entry;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final color = selected ? Colors.white : const Color(0xFFC5D0E0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: selected ? Colors.white.withValues(alpha: 0.08) : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          hoverColor: Colors.white.withValues(alpha: 0.06),
          onTap: () => context.go(entry.path),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border(
                left: BorderSide(
                  color: selected ? EdoraColors.secondary : Colors.transparent,
                  width: 3,
                ),
              ),
            ),
            child: Row(
              children: <Widget>[
                Icon(entry.icon, size: 17, color: selected ? EdoraColors.secondary : const Color(0xFF92A3BA)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    context.tr(entry.labelKey),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: context.l10n.isBangla ? 'HindSiliguri' : 'Inter',
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBar extends ConsumerWidget {
  const _TopBar({required this.location});

  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final actor = ref.watch(authControllerProvider);
    final sessions = ref.watch(sessionsProvider).valueOrNull ?? const <AcademicSession>[];
    final current = ref.watch(currentSessionProvider).valueOrNull;
    final settings = ref.watch(settingsProvider);
    final narrow = MediaQuery.sizeOf(context).width < 900;

    return Container(
      decoration: BoxDecoration(
        color: tokens.surface,
        border: Border(bottom: BorderSide(color: tokens.border)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: narrow ? 12 : 18, vertical: 10),
          child: Row(
        children: <Widget>[
          if (narrow) ...<Widget>[
            const EdoraLogo(size: 26, variant: EdoraLogoVariant.symbol),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _title(context, location),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ] else ...<Widget>[
            _SessionPicker(sessions: sessions, current: current),
            const SizedBox(width: 12),
            const Spacer(),
          ],
          if (!narrow)
            SizedBox(
              width: 260,
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => showQuickSearch(context, ref),
                child: IgnorePointer(
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: context.tr('misc.searchAll'),
                      prefixIcon: const Icon(Icons.search, size: 18),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                ),
              ),
            )
          else
            IconButton(
              onPressed: () => showQuickSearch(context, ref),
              icon: const Icon(Icons.search, size: 20),
              tooltip: context.tr('action.search'),
            ),
          IconButton(
            onPressed: () => context.go('/notices'),
            icon: const Icon(Icons.notifications_none_outlined, size: 20),
            tooltip: context.tr('nav.notices'),
          ),
          // On a phone these two are in the menu behind the picture, so the title has room.
          if (!narrow) ...<Widget>[
            IconButton(
              onPressed: () => ref.read(settingsProvider.notifier).toggleTheme(),
              icon: Icon(
                settings.themeMode == ThemeMode.dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                size: 20,
              ),
              tooltip: context.tr('settings.themeMode'),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  border: Border.all(color: tokens.border),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  settings.isBangla ? 'বাং' : 'EN',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(color: tokens.mutedText),
                ),
              ),
            ),
          ],
          PopupMenuButton<String>(
            tooltip: actor?.fullName ?? '',
            onSelected: (value) async {
              switch (value) {
                case 'profile':
                  await showProfileDialog(context, ref);
                case 'password':
                  await showChangePasswordDialog(context, ref);
                case 'theme':
                  await ref.read(settingsProvider.notifier).toggleTheme();
                case 'language':
                  await ref.read(settingsProvider.notifier).toggleLocale();
                case 'backup':
                  context.go('/backup');
                case 'signout':
                  final confirmed = await showConfirmDialog(
                    context,
                    title: context.tr('action.signOut'),
                    message: context.tr('auth.logoutConfirm'),
                    confirmLabel: context.tr('action.signOut'),
                    destructive: true,
                  );
                  if (confirmed) {
                    await ref.read(authControllerProvider.notifier).signOut();
                  }
              }
            },
            itemBuilder: (context) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(value: 'profile', child: Text(context.tr('auth.profile'))),
              PopupMenuItem<String>(value: 'password', child: Text(context.tr('auth.changePassword'))),
              if (narrow)
                PopupMenuItem<String>(
                  value: 'theme',
                  child: Row(
                    children: <Widget>[
                      Expanded(child: Text(context.tr('settings.themeMode'))),
                      const SizedBox(width: 12),
                      Icon(settings.themeMode == ThemeMode.dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined, size: 18),
                    ],
                  ),
                ),
              PopupMenuItem<String>(
                value: 'language',
                child: Text(settings.isBangla ? 'English' : 'বাংলা'),
              ),
              if (actor?.can(Perm.backupManage) ?? false)
                PopupMenuItem<String>(value: 'backup', child: Text(context.tr('nav.backup'))),
              const PopupMenuDivider(),
              PopupMenuItem<String>(value: 'signout', child: Text(context.tr('action.signOut'))),
            ],
            child: Row(
              children: <Widget>[
                InitialsAvatar(name: actor?.fullName ?? 'User', size: 30),
                const SizedBox(width: 8),
                if (!narrow)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        actor?.fullName ?? '',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      Text(
                        actor?.roleName ?? '',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: tokens.mutedText),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
      ),
      ),
    );
  }

  String _title(BuildContext context, String location) {
    for (final group in kNavigation) {
      for (final entry in group.entries) {
        if (location.startsWith(entry.path)) return context.tr(entry.labelKey);
      }
    }
    return context.tr('app.name');
  }
}

class _SessionPicker extends ConsumerWidget {
  const _SessionPicker({required this.sessions, required this.current});

  final List<AcademicSession> sessions;
  final AcademicSession? current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    return PopupMenuButton<int>(
      tooltip: context.tr('label.session'),
      onSelected: (id) async {
        final actor = ref.read(authControllerProvider);
        if (actor == null) return;
        try {
          await ref.read(academicsRepositoryProvider).setCurrentSession(actor, id);
          bumpDataFrom(ref);
        } on Object catch (error) {
          if (context.mounted) showToast(context, describeError(context, error), error: true);
        }
      },
      itemBuilder: (context) => <PopupMenuEntry<int>>[
        for (final session in sessions)
          PopupMenuItem<int>(
            value: session.id,
            child: Row(
              children: <Widget>[
                Icon(
                  session.isCurrent ? Icons.check_circle : Icons.circle_outlined,
                  size: 16,
                  color: session.isCurrent ? EdoraColors.secondary : tokens.mutedText,
                ),
                const SizedBox(width: 8),
                Text(session.name),
                if (session.isClosed) ...<Widget>[
                  const SizedBox(width: 8),
                  Text('(${context.tr('status.closed')})', style: Theme.of(context).textTheme.bodySmall),
                ],
              ],
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(border: Border.all(color: tokens.border), borderRadius: BorderRadius.circular(8)),
        child: Row(
          children: <Widget>[
            Icon(Icons.event_note_outlined, size: 15, color: tokens.mutedText),
            const SizedBox(width: 6),
            Text(
              current?.name ?? context.tr('academics.noCurrentSession'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(width: 4),
            Icon(Icons.expand_more, size: 15, color: tokens.mutedText),
          ],
        ),
      ),
    );
  }
}

/// Profile card with role, permissions summary and session actions.
Future<void> showProfileDialog(BuildContext context, WidgetRef ref) async {
  final actor = ref.read(authControllerProvider);
  if (actor == null) return;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(dialogContext.tr('auth.profile')),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                InitialsAvatar(name: actor.fullName, size: 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(actor.fullName, style: Theme.of(dialogContext).textTheme.titleMedium),
                      Text('@${actor.username} · ${actor.roleName}',
                          style: Theme.of(dialogContext).textTheme.bodySmall?.copyWith(color: dialogContext.tokens.mutedText)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            InfoRow(label: dialogContext.tr('label.email'), value: actor.email ?? '—'),
            InfoRow(label: dialogContext.tr('label.phone'), value: actor.phone ?? '—'),
            InfoRow(label: dialogContext.tr('label.permissions'), value: '${actor.permissions.length}'),
            const SizedBox(height: 10),
            Text(
              kLocalSecurityNotice,
              style: Theme.of(dialogContext).textTheme.bodySmall?.copyWith(color: dialogContext.tokens.mutedText),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(dialogContext.tr('action.close'))),
        FilledButton(
          onPressed: () {
            Navigator.pop(dialogContext);
            showChangePasswordDialog(context, ref);
          },
          child: Text(dialogContext.tr('auth.changePassword')),
        ),
      ],
    ),
  );
}
