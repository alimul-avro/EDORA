import '../../../core/utils/formatters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/local_sync/local_sync_widgets.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/providers.dart';
import '../../../core/security/permissions.dart';
import '../../../core/security/permissions.dart' as catalogue;
import '../../../core/services/settings_service.dart';
import '../../../core/services/update_widgets.dart';
import '../../../core/theme/edora_colors.dart';
import '../../../core/utils/app_exceptions.dart';
import '../../../shared/models/system.dart';
import '../../../shared/widgets/edora_form_dialog.dart';
import '../../../shared/widgets/module_page.dart';
import '../../../shared/widgets/primitives.dart';
import '../../authentication/data/auth_repository.dart';
import '../../authentication/presentation/auth_providers.dart';
import '../../authentication/presentation/password_dialog.dart';
import 'local_sync_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 5,
      child: ModulePage(
        title: context.tr('settings.title'),
        subtitle: context.tr('settings.subtitle'),
        toolbar: TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: <Widget>[
            Tab(text: context.tr('settings.school')),
            Tab(text: context.tr('settings.appearance')),
            Tab(text: context.tr('settings.users')),
            Tab(text: context.tr('settings.audit')),
            Tab(text: context.tr('settings.about')),
          ],
        ),
        child: TabBarView(
          children: <Widget>[
            const _SchoolTab(),
            const _AppearanceTab(),
            const _UsersTab(),
            const _AuditTab(),
            const _AboutTab(),
          ],
        ),
      ),
    );
  }
}

class _SchoolTab extends ConsumerStatefulWidget {
  const _SchoolTab();

  @override
  ConsumerState<_SchoolTab> createState() => _SchoolTabState();
}

class _SchoolTabState extends ConsumerState<_SchoolTab> {
  late AppSettings _draft = ref.read(settingsProvider);
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    return SingleChildScrollView(
      child: Column(
        children: <Widget>[
          PanelCard(
            title: context.tr('settings.school'),
            actions: <Widget>[
              EdoraPrimaryButton(
                label: context.tr('action.save'),
                icon: Icons.save_outlined,
                busy: _saving,
                onPressed: _save,
              ),
            ],
            child: Wrap(
              spacing: 14,
              runSpacing: 12,
              children: <Widget>[
                _field('settings.schoolName', _draft.schoolName, (v) => _draft = _draft.copyWith(schoolName: v)),
                _field('settings.schoolNameBn', _draft.schoolNameBn, (v) => _draft = _draft.copyWith(schoolNameBn: v)),
                _field('settings.schoolAddress', _draft.schoolAddress, (v) => _draft = _draft.copyWith(schoolAddress: v)),
                _field('settings.schoolPhone', _draft.schoolPhone, (v) => _draft = _draft.copyWith(schoolPhone: v)),
                _field('settings.schoolEmail', _draft.schoolEmail, (v) => _draft = _draft.copyWith(schoolEmail: v)),
                _field('settings.principalName', _draft.principalName, (v) => _draft = _draft.copyWith(principalName: v)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          PanelCard(
            title: context.tr('settings.brandAssets'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  context.tr('settings.brandHint'),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: context.tokens.mutedText),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 14,
                  runSpacing: 12,
                  children: <Widget>[
                    _field('settings.themeLight', _draft.brandLogoLight, (v) => _draft = _draft.copyWith(brandLogoLight: v)),
                    _field('settings.themeDark', _draft.brandLogoDark, (v) => _draft = _draft.copyWith(brandLogoDark: v)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: EdoraPrimaryButton(
              label: context.tr('action.save'),
              icon: Icons.save_outlined,
              busy: _saving,
              onPressed: _save,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${context.tr('label.updated')}: ${fmt.dateTime(DateTime.now())}',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: context.tokens.mutedText),
          ),
        ],
      ),
    );
  }

  Widget _field(String labelKey, String value, ValueChanged<String> onChanged) {
    return SizedBox(
      width: 300,
      child: TextFormField(
        initialValue: value,
        decoration: InputDecoration(labelText: context.tr(labelKey)),
        onChanged: onChanged,
      ),
    );
  }

  Future<void> _save() async {
    final actor = ref.read(authControllerProvider);
    if (actor == null || !actor.can(Perm.settingsManage)) {
      showToast(context, context.tr('error.permissionDenied'), error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(settingsProvider.notifier).save(_draft);
      if (mounted) showToast(context, context.tr('settings.saved'));
    } on Object catch (error) {
      if (mounted) showToast(context, describeError(context, error), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _AppearanceTab extends ConsumerWidget {
  const _AppearanceTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    return SingleChildScrollView(
      child: Column(
        children: <Widget>[
          PanelCard(
            title: context.tr('settings.appearance'),
            child: Column(
              children: <Widget>[
                RadioListTile<ThemeMode>(
                  value: ThemeMode.light,
                  groupValue: settings.themeMode,
                  title: Text(context.tr('settings.themeLight')),
                  onChanged: (value) => controller.updateThemeMode(value!),
                ),
                RadioListTile<ThemeMode>(
                  value: ThemeMode.dark,
                  groupValue: settings.themeMode,
                  title: Text(context.tr('settings.themeDark')),
                  onChanged: (value) => controller.updateThemeMode(value!),
                ),
                RadioListTile<ThemeMode>(
                  value: ThemeMode.system,
                  groupValue: settings.themeMode,
                  title: Text(context.tr('settings.themeSystem')),
                  onChanged: (value) => controller.updateThemeMode(value!),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          PanelCard(
            title: context.tr('settings.localization'),
            child: Column(
              children: <Widget>[
                RadioListTile<Locale>(
                  value: const Locale('en'),
                  groupValue: settings.locale,
                  title: const Text('English'),
                  onChanged: (value) => controller.updateLocale(value!),
                ),
                RadioListTile<Locale>(
                  value: const Locale('bn'),
                  groupValue: settings.locale,
                  title: const Text('বাংলা'),
                  onChanged: (value) => controller.updateLocale(value!),
                ),
                SwitchListTile(
                  value: settings.useBanglaNumerals,
                  title: Text(context.tr('settings.useBanglaNumerals')),
                  onChanged: (value) => controller.save(settings.copyWith(useBanglaNumerals: value)),
                ),
                SwitchListTile(
                  value: settings.lakhCroreGrouping,
                  title: Text(context.tr('settings.lakhCrore')),
                  onChanged: (value) => controller.save(settings.copyWith(lakhCroreGrouping: value)),
                ),
                ListTile(
                  title: Text(context.tr('settings.currencyCode')),
                  subtitle: Text('${settings.currencyCode} · ${settings.currencySymbol}'),
                  trailing: const Icon(Icons.edit_outlined, size: 16),
                  onTap: () async {
                    final saved = await showEdoraForm(
                      context,
                      title: context.tr('label.currency'),
                      fields: <FormFieldSpec>[
                        FormFieldSpec(key: 'code', label: context.tr('settings.currencyCode'), type: FieldType.text, initialValue: settings.currencyCode, required: true),
                        FormFieldSpec(key: 'symbol', label: context.tr('settings.currencySymbol'), type: FieldType.text, initialValue: settings.currencySymbol, required: true),
                        FormFieldSpec(key: 'date', label: context.tr('label.dateFormat'), type: FieldType.text, initialValue: settings.dateFormat),
                      ],
                      onSubmit: (values) async {
                        await controller.save(
                          settings.copyWith(
                            currencyCode: values['code'] as String? ?? settings.currencyCode,
                            currencySymbol: values['symbol'] as String? ?? settings.currencySymbol,
                            dateFormat: values['date'] as String? ?? settings.dateFormat,
                          ),
                        );
                        return null;
                      },
                    );
                    if (!saved && context.mounted) return;
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UsersTab extends ConsumerWidget {
  const _UsersTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actor = ref.watch(authControllerProvider);
    final users = ref.watch(usersProvider);
    final roles = ref.watch(rolesProvider);
    final canManage = actor?.can(Perm.usersManage) ?? false;
    return SingleChildScrollView(
      child: Column(
        children: <Widget>[
          PanelCard(
            title: context.tr('settings.users'),
            actions: <Widget>[
              if (canManage)
                TextButton.icon(
                  onPressed: () => _userForm(context, ref, actor),
                  icon: const Icon(Icons.person_add_alt_1_outlined, size: 16),
                  label: Text(context.tr('settings.addUser')),
                ),
            ],
            child: AsyncContent<List<UserRecord>>(
              value: users,
              isEmpty: (rows) => rows.isEmpty,
              builder: (rows) => Column(
                children: <Widget>[
                  for (final user in rows)
                    ListTile(
                      dense: true,
                      leading: InitialsAvatar(name: user.fullName, size: 30),
                      title: Text(user.fullName),
                      subtitle: Text('@${user.username} · ${user.roleName}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          if (user.mustChangePassword)
                            const Padding(
                              padding: EdgeInsets.only(right: 6),
                              child: Icon(Icons.key_outlined, size: 14, color: EdoraColors.warning),
                            ),
                          StatusBadge(status: user.isActive ? 'active' : 'inactive', dense: true),
                          if (canManage)
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 16),
                              onPressed: () => _userForm(context, ref, actor, user: user),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          PanelCard(
            title: context.tr('settings.rolePermissions'),
            child: AsyncContent<List<RoleRecord>>(
              value: roles,
              isEmpty: (rows) => rows.isEmpty,
              builder: (rows) => Column(
                children: <Widget>[
                  for (final role in rows)
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: Text(role.name),
                      subtitle: Text('${role.permissions.length} ${context.tr('label.permissions').toLowerCase()}'),
                      children: <Widget>[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: <Widget>[
                              for (final permission in catalogue.PermissionCatalog.items)
                                Chip(
                                  label: Text(permission.label, style: const TextStyle(fontSize: 10.5)),
                                  backgroundColor: role.permissions.contains(permission.code)
                                      ? EdoraColors.secondary.withValues(alpha: 0.14)
                                      : null,
                                  side: BorderSide(
                                    color: role.permissions.contains(permission.code)
                                        ? EdoraColors.secondary.withValues(alpha: 0.4)
                                        : context.tokens.border,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (canManage)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: () => _roleForm(context, ref, actor, role),
                              icon: const Icon(Icons.edit_outlined, size: 15),
                              label: Text(context.tr('action.edit')),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _userForm(BuildContext context, WidgetRef ref, AuthContext? actor, {UserRecord? user}) async {
    if (actor == null) return;
    final roles = await ref.read(authRepositoryProvider).roleOptions();
    if (!context.mounted) return;
    final saved = await showEdoraForm(
      context,
      title: user == null ? context.tr('settings.addUser') : context.tr('settings.editUser'),
      fields: <FormFieldSpec>[
        FormFieldSpec(key: 'full_name', label: context.tr('label.name'), type: FieldType.text, required: true),
        FormFieldSpec(key: 'username', label: context.tr('label.username'), type: FieldType.text, required: true),
        FormFieldSpec(
          key: 'role',
          label: context.tr('label.role'),
          type: FieldType.dropdown,
          required: true,
          options: <FormOption>[for (final role in roles) FormOption(value: role.id, label: role.name)],
        ),
        FormFieldSpec(key: 'email', label: context.tr('label.email'), type: FieldType.text),
        FormFieldSpec(key: 'phone', label: context.tr('label.phone'), type: FieldType.text),
        if (user == null)
          FormFieldSpec(key: 'password', label: context.tr('label.password'), type: FieldType.text, required: true),
        FormFieldSpec(key: 'active', label: context.tr('status.active'), type: FieldType.switchField, initialValue: user?.isActive ?? true),
      ],
      initialValues: <String, Object?>{
        if (user != null) ...<String, Object?>{
          'full_name': user.fullName,
          'username': user.username,
          'role': user.roleId,
          'email': user.email,
          'phone': user.phone,
          'active': user.isActive,
        },
      },
      onSubmit: (values) async {
        try {
          final repository = ref.read(authRepositoryProvider);
          final draft = UserDraft(
            username: values['username'] as String? ?? '',
            fullName: values['full_name'] as String? ?? '',
            roleId: values['role'] as int? ?? 0,
            email: values['email'] as String?,
            phone: values['phone'] as String?,
            password: values['password'] as String?,
            isActive: values['active'] == true,
          );
          if (user == null) {
            await repository.createUser(actor, draft);
          } else {
            await repository.updateUser(actor, user.id, draft);
          }
          AppException? failure;
          try {
            ref.invalidate(usersProvider);
          } on Object catch (error) {
            failure = error is AppException ? error : null;
          }
          return failure?.messageKey;
        } on AppException catch (error) {
          return error.messageKey;
        }
      },
    );
    if (saved) ref.invalidate(usersProvider);
  }

  Future<void> _roleForm(BuildContext context, WidgetRef ref, AuthContext? actor, RoleRecord role) async {
    if (actor == null) return;
    final saved = await showEdoraForm(
      context,
      title: role.name,
      fields: <FormFieldSpec>[
        FormFieldSpec(key: 'name', label: context.tr('label.name'), type: FieldType.text, initialValue: role.name, required: true),
        FormFieldSpec(
          key: 'permissions',
          label: context.tr('label.permissions'),
          type: FieldType.multiSelect,
          options: <FormOption>[
            for (var i = 0; i < catalogue.PermissionCatalog.items.length; i++)
              FormOption(value: i, label: catalogue.PermissionCatalog.items[i].label),
          ],
          initialValue: <int>[
            for (var i = 0; i < catalogue.PermissionCatalog.items.length; i++)
              if (role.permissions.contains(catalogue.PermissionCatalog.items[i].code)) i,
          ],
          fullWidth: true,
        ),
      ],
      onSubmit: (values) async {
        final indices = values['permissions'] as List<int>? ?? const <int>[];
        try {
          await ref.read(authRepositoryProvider).saveRole(
                actor,
                id: role.id,
                code: role.code,
                name: values['name'] as String? ?? role.name,
                description: role.description,
                permissions: <String>[
                  for (final index in indices) catalogue.PermissionCatalog.items[index].code,
                ],
              );
          return null;
        } on AppException catch (error) {
          return error.messageKey;
        }
      },
    );
    if (saved) {
      ref.invalidate(rolesProvider);
      await ref.read(authControllerProvider.notifier).refresh();
    }
  }
}

class _AuditTab extends ConsumerWidget {
  const _AuditTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder<List<AuditEntry>>(
      future: ref.read(auditServiceProvider).recent(limit: 150),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const LoadingState();
        final rows = snapshot.data ?? const <AuditEntry>[];
        if (rows.isEmpty) return EmptyState(title: context.tr('label.auditLog'));
        return ListView.separated(
          itemCount: rows.length,
          separatorBuilder: (context, index) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final entry = rows[index];
            return ListTile(
              dense: true,
              leading: const Icon(Icons.history, size: 16),
              title: Text(entry.action.replaceAll('_', ' ')),
              subtitle: Text('${entry.entity}${entry.details == null ? '' : ' · ${entry.details}'}'),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(entry.username ?? '—', style: Theme.of(context).textTheme.labelSmall),
                  Text(
                    context.fmt.dateTime(entry.createdAt),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontSize: 9.5,
                          color: context.tokens.mutedText,
                        ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _AboutTab extends ConsumerWidget {
  const _AboutTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actor = ref.watch(authControllerProvider);
    final schema = ref.watch(schemaVersionProvider);
    final bengali = ref.watch(settingsProvider).isBangla;
    return SingleChildScrollView(
      child: Column(
        children: <Widget>[
          PanelCard(
            title: context.tr('settings.about'),
            child: Column(
              children: <Widget>[
                DetailRow(label: context.tr('misc.version'), value: 'EDORA ${AppInfo.version} (${AppInfo.build})'),
                DetailRow(label: context.tr('settings.schema'), value: 'v${schema.valueOrNull ?? AppInfo.schemaVersion}'),
                DetailRow(label: context.tr('label.server'), value: AppInfo.databaseFileName),
                DetailRow(label: context.tr('label.role'), value: actor?.roleName ?? '—'),
                DetailRow(label: context.tr('label.backup'), value: AppInfo.backupExtension),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // It shares everything, accounts included, so it needs the right to manage accounts.
          if (actor?.can(Perm.usersManage) ?? false) ...<Widget>[
            PanelCard(
              title: LocalSyncTexts(AppInfo.name, bengali: bengali).devices,
              child: LocalSyncSettings(
                ref.watch(localSyncProvider),
                bengali: bengali,
                extra: bengali
                    ? 'ইউজার অ্যাকাউন্ট ও পাসওয়ার্ডও শেয়ার হবে। দুই ডিভাইসে একই ইউজারনেম থাকলে পিসির পাসওয়ার্ড কার্যকর হবে।'
                    : 'User accounts and their passwords are shared too. Where both devices have the same username, '
                        'the password of the PC counts.',
              ),
            ),
            const SizedBox(height: 12),
          ],
          PanelCard(
            title: UpdateTexts(bengali: bengali).title,
            child: UpdateSettings(bengali: bengali),
          ),
          const SizedBox(height: 12),
          PanelCard(
            title: context.tr('auth.changePassword'),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    kLocalSecurityNotice,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: context.tokens.mutedText),
                  ),
                ),
                const SizedBox(width: 12),
                EdoraPrimaryButton(
                  label: context.tr('auth.changePassword'),
                  icon: Icons.lock_reset_outlined,
                  onPressed: () => showChangePasswordDialog(context, ref),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
