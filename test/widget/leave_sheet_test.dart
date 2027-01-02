import 'dart:io';

import 'package:edora/core/database/app_database.dart';
import 'package:edora/core/database/seed.dart';
import 'package:edora/core/localization/app_localizations.dart';
import 'package:edora/core/providers.dart';
import 'package:edora/core/router/app_router.dart';
import 'package:edora/core/security/permissions.dart';
import 'package:edora/core/services/bootstrap_scope.dart';
import 'package:edora/core/theme/edora_theme.dart';
import 'package:edora/core/utils/formatters.dart';
import 'package:edora/features/authentication/presentation/auth_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  testWidgets('the Back key and the menu ask before unsaved attendance is dropped', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      await initializeDateFormatting('en');
      final dir = Directory.systemTemp.createTempSync('edora_leave');
      final db = await AppDatabase.open(path: '${dir.path}/edora.db', factory: databaseFactoryFfi);
      await SeedData.ensure(db.db);
      for (final sql in <String>[
        "INSERT INTO academic_sessions(id, name, start_date, end_date, is_current, created_at) VALUES(1, '2026-2027', '2026-06-01', '2027-05-31', 1, '2026-06-01')",
        "INSERT INTO classes(id, name, level_order, created_at) VALUES(1, 'Class 6', 6, '2027-01-01')",
        "INSERT INTO sections(id, class_id, name, created_at) VALUES(1, 1, 'A', '2027-01-01')",
        "INSERT INTO students(id, student_uid, admission_no, full_name, current_class_id, current_section_id, created_at, updated_at) "
            "VALUES(1, 'E1', 'A1', 'Rahim', 1, 1, '2027-01-01', '2027-01-01')",
        "INSERT INTO enrollments(student_id, session_id, class_id, section_id, roll_no, enrolled_on) VALUES(1, 1, 1, 1, 1, '2026-06-01')",
      ]) {
        await db.db.execute(sql);
      }
      final c = ProviderContainer(overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        initialAuthProvider.overrideWithValue(const AuthContext.system()),
        needsSetupProvider.overrideWith((ref) => false),
      ]);
      final router = c.read(routerProvider);

      Future<void> settle() async {
        for (var i = 0; i < 15; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 30));
          await tester.pump(const Duration(milliseconds: 60));
        }
      }

      String at() => router.routerDelegate.currentConfiguration.uri.path;
      Future<void> back() async {
        await tester.binding.handlePopRoute();
        await settle();
      }

      await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: FormattersScope(
          formatters: c.read(formattersProvider),
          child: MaterialApp.router(
            theme: EdoraTheme.light(),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            routerConfig: router,
          ),
        ),
      ));
      await settle();

      // Nothing was marked, so nothing is asked.
      router.go('/attendance');
      await settle();
      expect(find.text('Rahim'), findsOneWidget);
      await back();
      expect(at(), '/dashboard');

      router.go('/attendance');
      await settle();
      await tester.ensureVisible(find.text('Present').last);
      await tester.tap(find.text('Present').last);
      await settle();
      for (final leave in <Future<void> Function()>[
        back,
        () async {
          await tester.tap(find.text('Fees'));
          await settle();
        },
      ]) {
        await leave();
        expect(find.text('Discard unsaved changes?'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await settle();
        expect(at(), '/attendance');
        expect(find.text('Rahim'), findsOneWidget);
      }

      await back();
      await tester.tap(find.text('Discard'));
      await settle();
      expect(at(), '/dashboard');

      await tester.pumpWidget(const SizedBox());
      c.dispose();
      await db.close();
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows can hold a file a moment longer.
      }
    });
  });
}
