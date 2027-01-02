import 'dart:io';

import 'package:edora/core/database/app_database.dart';
import 'package:edora/core/database/seed.dart';
import 'package:edora/core/localization/app_localizations.dart';
import 'package:edora/core/providers.dart';
import 'package:edora/core/repositories.dart';
import 'package:edora/core/security/permissions.dart';
import 'package:edora/core/theme/edora_theme.dart';
import 'package:edora/core/utils/formatters.dart';
import 'package:edora/features/authentication/presentation/auth_providers.dart';
import 'package:edora/features/students/presentation/students_screen.dart';
import 'package:edora/shared/widgets/primitives.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  testWidgets('a long list says when it is cut, keeps its place, and follows other devices', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1366, 768);
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      await initializeDateFormatting('en');
      final dir = Directory.systemTemp.createTempSync('edora_lists');
      final db = await AppDatabase.open(path: '${dir.path}/edora.db', factory: databaseFactoryFfi);
      await SeedData.ensure(db.db);
      Future<void> add(int from, int to, String name) => db.db.execute('''
        WITH RECURSIVE k(i) AS (SELECT $from UNION ALL SELECT i + 1 FROM k WHERE i < $to)
        INSERT INTO students(student_uid, admission_no, full_name, created_at, updated_at)
        SELECT 'EDU-' || i, 'ADM-' || i, '$name ' || printf('%04d', i), '2027-01-02', '2027-01-02' FROM k
      ''');
      await add(1, 620, 'Student');

      final c = ProviderContainer(overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        initialAuthProvider.overrideWithValue(const AuthContext.system()),
      ]);
      expect(await c.read(studentsRepositoryProvider).list(), hasLength(620), reason: 'an export has everybody');

      Future<void> settle() async {
        for (var i = 0; i < 12; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 30));
          await tester.pump(const Duration(milliseconds: 30));
        }
      }

      await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          theme: EdoraTheme.light(),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: FormattersScope(formatters: c.read(formattersProvider), child: const Scaffold(body: StudentsScreen())),
        ),
      ));
      await settle();
      expect(find.text('Showing 500 of 620'), findsOneWidget);
      await tester.tap(find.text('Show all'));
      await settle();
      expect(find.text('Showing 620 of 620'), findsOneWidget);
      expect(find.text('Show all'), findsNothing);

      // Scrolled down, a change that came from another device must not throw the reader out.
      await tester.drag(find.text('Student 0005'), const Offset(0, -400));
      await settle();
      expect(find.text('Student 0001'), findsNothing);
      final seen = tester.getTopLeft(find.text('Student 0012'));
      await add(621, 621, 'Zara');
      c.read(dataRevisionProvider.notifier).state++;
      await tester.pump();
      expect(find.byType(LoadingState), findsNothing);
      expect(find.text('Student 0012'), findsOneWidget);
      await settle();
      expect(find.text('Showing 621 of 621'), findsOneWidget);
      expect(tester.getTopLeft(find.text('Student 0012')), seen);

      // Typing looks once, after the last letter.
      await tester.enterText(find.byType(TextField).first, 'zar');
      await tester.pump(const Duration(milliseconds: 20));
      expect(find.text('Showing 621 of 621'), findsOneWidget);
      await settle();
      expect(find.text('Zara 0621'), findsOneWidget);
      expect(find.text('Showing 1 of 1'), findsOneWidget);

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