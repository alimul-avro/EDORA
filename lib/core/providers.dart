import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../shared/models/map_utils.dart';
import 'database/app_database.dart';
import 'services/audit_service.dart';
import 'services/settings_service.dart';
import 'utils/formatters.dart';

/// Overridden in `bootstrap.dart` with the opened, migrated database.
final databaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError('databaseProvider must be overridden before runApp');
});

/// Bumped after every mutation. List providers watch it, which gives the whole
/// app a single, predictable cache-invalidation point instead of ad-hoc
/// `ref.invalidate` calls scattered across screens.
final dataRevisionProvider = StateProvider<int>((ref) => 0);

void bumpData(Ref ref) => ref.read(dataRevisionProvider.notifier).state++;

/// Same as [bumpData] but for widget-level refs.
void bumpDataFrom(WidgetRef ref) => ref.read(dataRevisionProvider.notifier).state++;

/// Settings loaded before the first frame, so the theme and language apply
/// immediately without a flash of the default theme.
final initialSettingsProvider = Provider<AppSettings>((ref) => AppSettings.defaults);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(ref.watch(databaseProvider)),
);

final auditServiceProvider = Provider<AuditService>(
  (ref) => AuditService(ref.watch(databaseProvider)),
);

/// Holds the live settings. Every change is persisted before it is published so
/// a restart restores the same theme, language and school identity.
class SettingsController extends StateNotifier<AppSettings> {
  SettingsController(this._repository, AppSettings initial) : super(initial);

  final SettingsRepository _repository;

  Future<void> save(AppSettings next) async {
    await _repository.save(next);
    state = next;
  }

  Future<void> updateThemeMode(ThemeMode mode) => save(state.copyWith(themeMode: mode));

  Future<void> toggleTheme() => save(
        state.copyWith(
          themeMode: state.themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark,
        ),
      );

  Future<void> updateLocale(Locale locale) => save(state.copyWith(locale: locale));

  Future<void> toggleLocale() => updateLocale(
        state.locale.languageCode == 'bn' ? const Locale('en') : const Locale('bn'),
      );

  Future<void> reload() async => state = await _repository.load();
}

final settingsProvider = StateNotifierProvider<SettingsController, AppSettings>(
  (ref) => SettingsController(
    ref.watch(settingsRepositoryProvider),
    ref.watch(initialSettingsProvider),
  ),
);

final formattersProvider = Provider<Formatters>((ref) => ref.watch(settingsProvider).formatters);

/// Convenience: total row count of a table, used by the settings screen.
final schemaVersionProvider = FutureProvider<int>((ref) async {
  final db = ref.watch(databaseProvider);
  final rows = await db.raw('PRAGMA user_version');
  return rows.isEmpty ? 0 : asInt(rows.first.values.first);
});
