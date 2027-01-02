import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:sqflite_common/sqlite_api.dart';

import '../constants/app_constants.dart';
import '../database/app_database.dart';
import '../utils/folders.dart';
import '../utils/formatters.dart';

/// Persisted application configuration (school identity, appearance, formats).
@immutable
class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.light,
    this.locale = const Locale('en'),
    this.currencyCode = 'BDT',
    this.currencySymbol = '৳',
    this.dateFormat = 'dd MMM yyyy',
    this.useBanglaNumerals = false,
    this.lakhCroreGrouping = true,
    this.schoolName = '',
    this.schoolNameBn = '',
    this.schoolAddress = '',
    this.schoolPhone = '',
    this.schoolEmail = '',
    this.principalName = '',
    this.brandLogoLight = '',
    this.brandLogoDark = '',
    this.brandSymbolLight = '',
    this.brandSymbolDark = '',
    this.defaultGradingSystemId,
    this.setupCompleted = false,
  });

  final ThemeMode themeMode;
  final Locale locale;
  final String currencyCode;
  final String currencySymbol;
  final String dateFormat;
  final bool useBanglaNumerals;
  final bool lakhCroreGrouping;
  final String schoolName;
  final String schoolNameBn;
  final String schoolAddress;
  final String schoolPhone;
  final String schoolEmail;
  final String principalName;
  final String brandLogoLight;
  final String brandLogoDark;
  final String brandSymbolLight;
  final String brandSymbolDark;
  final int? defaultGradingSystemId;
  final bool setupCompleted;

  bool get isBangla => locale.languageCode == 'bn';

  String get displaySchoolName =>
      isBangla && schoolNameBn.isNotEmpty ? schoolNameBn : (schoolName.isEmpty ? 'EDORA' : schoolName);

  String get displaySchoolNameAlt => isBangla ? schoolName : schoolNameBn;

  Formatters get formatters => Formatters(
        languageCode: locale.languageCode,
        currencySymbol: currencySymbol,
        currencyCode: currencyCode,
        datePattern: dateFormat,
        useBanglaNumerals: useBanglaNumerals,
        lakhCroreGrouping: lakhCroreGrouping,
      );

  String get themeCode => switch (themeMode) {
        ThemeMode.system => 'system',
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
      };

  static ThemeMode themeModeFrom(String? value) => switch (value) {
        'dark' => ThemeMode.dark,
        'system' => ThemeMode.system,
        _ => ThemeMode.light,
      };

  static const defaults = AppSettings();

  AppSettings copyWith({
    ThemeMode? themeMode,
    Locale? locale,
    String? currencyCode,
    String? currencySymbol,
    String? dateFormat,
    bool? useBanglaNumerals,
    bool? lakhCroreGrouping,
    String? schoolName,
    String? schoolNameBn,
    String? schoolAddress,
    String? schoolPhone,
    String? schoolEmail,
    String? principalName,
    String? brandLogoLight,
    String? brandLogoDark,
    String? brandSymbolLight,
    String? brandSymbolDark,
    int? defaultGradingSystemId,
    bool? setupCompleted,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      locale: locale ?? this.locale,
      currencyCode: currencyCode ?? this.currencyCode,
      currencySymbol: currencySymbol ?? this.currencySymbol,
      dateFormat: dateFormat ?? this.dateFormat,
      useBanglaNumerals: useBanglaNumerals ?? this.useBanglaNumerals,
      lakhCroreGrouping: lakhCroreGrouping ?? this.lakhCroreGrouping,
      schoolName: schoolName ?? this.schoolName,
      schoolNameBn: schoolNameBn ?? this.schoolNameBn,
      schoolAddress: schoolAddress ?? this.schoolAddress,
      schoolPhone: schoolPhone ?? this.schoolPhone,
      schoolEmail: schoolEmail ?? this.schoolEmail,
      principalName: principalName ?? this.principalName,
      brandLogoLight: brandLogoLight ?? this.brandLogoLight,
      brandLogoDark: brandLogoDark ?? this.brandLogoDark,
      brandSymbolLight: brandSymbolLight ?? this.brandSymbolLight,
      brandSymbolDark: brandSymbolDark ?? this.brandSymbolDark,
      defaultGradingSystemId: defaultGradingSystemId ?? this.defaultGradingSystemId,
      setupCompleted: setupCompleted ?? this.setupCompleted,
    );
  }

  Map<String, String> toKeyValues() => <String, String>{
        SettingKeys.themeMode: themeCode,
        SettingKeys.locale: locale.languageCode,
        SettingKeys.currencyCode: currencyCode,
        SettingKeys.currencySymbol: currencySymbol,
        SettingKeys.dateFormat: dateFormat,
        SettingKeys.useBanglaNumerals: useBanglaNumerals ? '1' : '0',
        SettingKeys.lakhCroreGrouping: lakhCroreGrouping ? '1' : '0',
        SettingKeys.schoolName: schoolName,
        SettingKeys.schoolNameBn: schoolNameBn,
        SettingKeys.schoolAddress: schoolAddress,
        SettingKeys.schoolPhone: schoolPhone,
        SettingKeys.schoolEmail: schoolEmail,
        SettingKeys.principalName: principalName,
        SettingKeys.brandLogoLight: brandLogoLight,
        SettingKeys.brandLogoDark: brandLogoDark,
        SettingKeys.brandSymbolLight: brandSymbolLight,
        SettingKeys.brandSymbolDark: brandSymbolDark,
        if (defaultGradingSystemId != null)
          SettingKeys.defaultGradingSystemId: '$defaultGradingSystemId',
        SettingKeys.setupCompleted: setupCompleted ? '1' : '0',
      };

  factory AppSettings.fromKeyValues(Map<String, String> values) {
    String read(String key, [String fallback = '']) => values[key] ?? fallback;
    return AppSettings(
      themeMode: themeModeFrom(values[SettingKeys.themeMode]),
      locale: Locale(read(SettingKeys.locale, 'en') == 'bn' ? 'bn' : 'en'),
      currencyCode: read(SettingKeys.currencyCode, 'BDT'),
      currencySymbol: read(SettingKeys.currencySymbol, '৳'),
      dateFormat: read(SettingKeys.dateFormat, 'dd MMM yyyy'),
      useBanglaNumerals: read(SettingKeys.useBanglaNumerals) == '1',
      lakhCroreGrouping: read(SettingKeys.lakhCroreGrouping, '1') == '1',
      schoolName: read(SettingKeys.schoolName),
      schoolNameBn: read(SettingKeys.schoolNameBn),
      schoolAddress: read(SettingKeys.schoolAddress),
      schoolPhone: read(SettingKeys.schoolPhone),
      schoolEmail: read(SettingKeys.schoolEmail),
      principalName: read(SettingKeys.principalName),
      brandLogoLight: read(SettingKeys.brandLogoLight),
      brandLogoDark: read(SettingKeys.brandLogoDark),
      brandSymbolLight: read(SettingKeys.brandSymbolLight),
      brandSymbolDark: read(SettingKeys.brandSymbolDark),
      defaultGradingSystemId: int.tryParse(read(SettingKeys.defaultGradingSystemId)),
      setupCompleted: read(SettingKeys.setupCompleted) == '1',
    );
  }
}

/// Key/value persistence for settings and session pointers.
class SettingsRepository {
  SettingsRepository(this._db);

  final AppDatabase _db;

  Future<Map<String, String>> readAll() async {
    final rows = await _db.db.query('app_settings');
    return <String, String>{
      for (final row in rows) '${row['key']}': '${row['value']}',
    };
  }

  Future<AppSettings> load() async => AppSettings.fromKeyValues(await readAll());

  Future<String?> read(String key) async {
    final rows = await _db.db.query('app_settings', columns: <String>['value'], where: 'key = ?', whereArgs: <Object?>[key]);
    return rows.isEmpty ? null : '${rows.first['value']}';
  }

  Future<void> put(DatabaseExecutor executor, String key, String value) async {
    await executor.insert(
      'app_settings',
      <String, Object?>{'key': key, 'value': value, 'updated_at': nowStamp()},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> save(AppSettings settings) async {
    final stamp = nowStamp();
    final values = settings.toKeyValues();
    await _db.transaction((txn) async {
      final before = <Object?, Object?>{
        for (final row in await txn.query('app_settings')) row['key']: row['value'],
      };
      for (final entry in values.entries) {
        // An unchanged value must not look newer than a change on another device.
        if (before[entry.key] == entry.value) continue;
        await txn.insert(
          'app_settings',
          <String, Object?>{'key': entry.key, 'value': entry.value, 'updated_at': stamp},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<void> writeValue(String key, String value) async {
    await put(_db.db, key, value);
  }

  Future<void> clear(DatabaseExecutor executor, String key) async {
    await executor.delete('app_settings', where: 'key = ?', whereArgs: <Object?>[key]);
  }

  Future<void> clearValue(String key) async {
    await clear(_db.db, key);
  }
}
