import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:edora/app/app.dart';
import 'package:edora/core/database/app_database.dart';
import 'package:edora/core/database/edora_sync.dart';
import 'package:edora/core/database/seed.dart';
import 'package:edora/core/providers.dart';
import 'package:edora/core/repositories.dart';
import 'package:edora/core/router/app_router.dart';
import 'package:edora/core/security/permissions.dart';
import 'package:edora/features/authentication/presentation/auth_providers.dart';
import 'package:edora/core/services/bootstrap_scope.dart';
import 'package:edora/features/academics/presentation/academics_providers.dart';
import 'package:edora/features/settings/presentation/local_sync_provider.dart';
import 'package:edora/shared/models/attendance.dart';
import 'package:edora/shared/models/examination.dart';
import 'package:edora/features/students/data/students_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Opens every screen with a small school in it, on a PC and on a phone, and fails when one of
/// them has a layout error. With EDORA_PICTURES set to a folder, it also saves a picture of each.
const AuthContext _system = AuthContext.system();

const List<String> _names = <String>[
  'Ayesha Rahman', 'Tanvir Hasan', 'Nusrat Jahan Chowdhury', 'Rafiul Islam', 'Sadia Akter', 'Mehedi Hasan Mridha', //
  'Farhana Yasmin', 'Arif Hossain', 'Tasnim Ferdous', 'Shakib Ahmed', 'Mim Akter', 'Jubayer Al Mahmud',
];

Future<int> _school(ProviderContainer c) async {
  final academics = c.read(academicsRepositoryProvider);
  final students = c.read(studentsRepositoryProvider);
  final employees = c.read(employeesRepositoryProvider);
  final exams = c.read(examinationsRepositoryProvider);
  final fees = c.read(feesRepositoryProvider);
  final now = DateTime.now();
  final session = (await academics.currentSession())!;
  final classId = await academics.saveClass(_system, name: 'Class 8', code: 'C8', levelOrder: 8);
  final sectionId = await academics.saveSection(_system, classId: classId, name: 'A', capacity: 40, room: '204');
  final subjects = <int>[
    for (final name in <String>['Bangla', 'English', 'Mathematics', 'General Science'])
      await academics.saveSubject(_system, name: name, classId: classId, code: name.substring(0, 3).toUpperCase()),
  ];
  final ids = <int>[
    for (final (i, name) in _names.indexed)
      await students.create(
        _system,
        StudentDraft(
          fullName: name,
          sessionId: session.id,
          classId: classId,
          sectionId: sectionId,
          rollNo: i + 1,
          admissionDate: DateTime(now.year, 1, 2),
          guardian: GuardianDraft(fullName: 'Parent of $name', relation: 'father', phone: '0171234${5000 + i}'),
        ),
      ),
  ];
  final teachers = <int>[
    for (final (i, name) in <String>['Kamrul Hasan', 'Shirin Sultana', 'Abdul Karim'].indexed)
      await employees.create(
        _system,
        fullName: name,
        designation: i == 2 ? 'Accountant' : 'Senior Teacher',
        type: i == 2 ? 'staff' : 'teacher',
        department: 'Science',
        joiningDate: DateTime(2020, 1, 1),
        phone: '0181234500$i',
        basicSalary: 32000,
      ),
  ];
  for (var day = 0; day < 7; day++) {
    await c.read(attendanceRepositoryProvider).saveStudentAttendance(
          _system,
          date: now.subtract(Duration(days: day)),
          entries: <AttendanceEntry>[
            for (final (i, id) in ids.indexed)
              AttendanceEntry(personId: id, name: '', status: (i + day) % 7 == 0 ? 'absent' : (i + day) % 9 == 0 ? 'late' : 'present'),
          ],
          allowCorrection: true,
        );
  }
  final exam = await exams.create(_system, name: 'First Term Examination', sessionId: session.id, classId: classId, startDate: now);
  for (final subject in subjects) {
    await exams.addSchedule(_system, examId: exam, subjectId: subject, classId: classId, examDate: now, fullMark: 100, passMark: 33);
  }
  await exams.saveMarks(_system, examId: exam, entries: <MarkEntry>[
    for (final (i, id) in ids.indexed)
      for (final (j, subject) in subjects.indexed) MarkEntry(studentId: id, subjectId: subject, marks: 42.0 + (i * 13 + j * 17) % 55),
  ]);
  final category = await fees.saveCategory(_system, name: 'Monthly Tuition', frequency: 'monthly');
  await fees.saveStructure(_system, sessionId: session.id, classId: classId, categoryId: category, amount: 1500, dueDay: 10);
  await fees.generateInvoices(
    _system,
    sessionId: session.id,
    classId: classId,
    categoryId: category,
    periodLabel: '${now.year}-${'${now.month}'.padLeft(2, '0')}',
    dueDate: DateTime(now.year, now.month, 10),
  );
  for (final (i, invoice) in (await fees.invoices()).take(7).indexed) {
    await fees.collectPayment(_system,
        invoiceId: invoice.id, amount: i.isEven ? 1500 : 700, method: i.isEven ? 'cash' : 'bkash', paidOn: now, clientToken: 'p$i');
  }
  await c.read(expensesRepositoryProvider).create(_system, title: 'Electricity bill', amount: 4200, expenseDate: now, paymentMethod: 'cash');
  await c.read(admissionsRepositoryProvider).create(_system,
      applicantName: 'Labiba Noor', guardianName: 'Noor Alam', guardianPhone: '01912345678', desiredClassId: classId);
  await c.read(noticesRepositoryProvider).create(_system,
      title: 'Parents meeting on Thursday', body: 'All parents of Class 8 are invited at 10:00 in the hall.', isPinned: true);
  for (var day = 0; day < 5; day++) {
    for (var period = 1; period <= 3; period++) {
      await c.read(timetableRepositoryProvider).saveSlot(
            _system,
            sessionId: session.id,
            classId: classId,
            sectionId: sectionId,
            dayOfWeek: day,
            periodNo: period,
            startTime: '${'${8 + period}'.padLeft(2, '0')}:00',
            endTime: '${'${8 + period}'.padLeft(2, '0')}:45',
            subjectId: subjects[(day + period) % subjects.length],
            // A teacher can't be in two rooms, but one a day is fine.
            employeeId: teachers[period % 2],
            room: '204',
          );
    }
  }
  return exam;
}

/// Tests draw boxes instead of letters until the app's own fonts are loaded.
Future<void> _fonts() async {
  final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List<dynamic>;
  for (final family in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(family['family'] as String);
    for (final font in (family['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(Uri.decodeFull(font['asset'] as String)));
    }
    await loader.load();
  }
}

void main() {
  final pictures = Platform.environment['EDORA_PICTURES'];
  const look = ValueKey<String>('picture');

  for (final (device, size, language, theme) in const <(String, Size, String, ThemeMode)>[
    ('pc', Size(1366, 768), 'en', ThemeMode.light),
    ('phone', Size(390, 800), 'en', ThemeMode.light),
    ('small phone', Size(340, 680), 'bn', ThemeMode.dark),
  ]) {
    testWidgets('every screen fits a $device', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      final problems = <String>{};
      var where = '';
      final report = FlutterError.onError;
      FlutterError.onError = (details) => problems.add('$where: ${details.exceptionAsString().split('\n').first}');

      await tester.runAsync(() async {
        await _fonts();
        await initializeDateFormatting('en');
        await initializeDateFormatting('bn');
        final dir = Directory.systemTemp.createTempSync('edora_screens');
        final db = await AppDatabase.open(path: '${dir.path}/edora.db', factory: databaseFactoryFfi);
        await SeedData.ensure(db.db);
        Future<ProviderContainer> start(AuthContext? session, {bool setup = false}) async {
          final settings = await ProviderContainer(overrides: <Override>[databaseProvider.overrideWithValue(db)])
              .read(settingsRepositoryProvider)
              .load();
          return ProviderContainer(overrides: <Override>[
            databaseProvider.overrideWithValue(db),
            initialSettingsProvider.overrideWithValue(settings.copyWith(themeMode: theme, locale: Locale(language))),
            initialAuthProvider.overrideWithValue(session),
            needsSetupProvider.overrideWith((ref) => setup),
            passwordHashIterationsProvider.overrideWithValue(1000),
            localSyncProvider.overrideWith((ref) => edoraSync(db, directory: () async => dir, testNetwork: true)),
          ]);
        }

        Future<void> settle() async {
          for (var i = 0; i < 8; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 25));
            await tester.pump(const Duration(milliseconds: 200));
          }
        }

        Future<void> picture(String name) async {
          if (pictures == null) return;
          final image = await tester.renderObject<RenderRepaintBoundary>(find.byKey(look)).toImage();
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$pictures/$device $name.png')
            ..parent.createSync(recursive: true)
            ..writeAsBytesSync(data!.buffer.asUint8List());
          image.dispose();
        }

        Future<void> show(ProviderContainer c) async {
          await tester.pumpWidget(RepaintBoundary(
            key: look,
            child: UncontrolledProviderScope(key: ObjectKey(c), container: c, child: const EdoraApp()),
          ));
          await settle();
        }

        where = 'setup';
        final first = await start(null, setup: true);
        await show(first);
        await picture('00 setup');
        final auth = first.read(authRepositoryProvider);
        await auth.completeFirstRun(username: 'admin', password: 'password1', fullName: 'Rezaul Karim', schoolName: 'Green Valley School');
        where = 'login';
        await show(await start(null));
        await picture('01 login');
        final actor = await auth.signIn(username: 'admin', password: 'password1');
        final c = await start(actor);
        final exam = await _school(c);
        await show(c);
        final student = (await db.raw('SELECT id FROM students ORDER BY id LIMIT 1')).single['id'];
        for (final (i, path) in <String>[
          'dashboard', 'students', 'students/$student', 'admissions', 'guardians', 'teachers', 'staff', 'academics', //
          'attendance', 'examinations', 'examinations/$exam/marks', 'results', 'timetable', 'fees', 'expenses', 'payroll',
          'notices', 'reports', 'settings', 'backup',
        ].indexed) {
          where = path;
          c.read(routerProvider).go('/$path');
          await settle();
          await picture('${'${i + 2}'.padLeft(2, '0')} ${path.replaceAll('/', ' ')}');
        }
        await tester.pumpWidget(const SizedBox());
        await settle();
        await db.close();
        try {
          dir.deleteSync(recursive: true);
        } on FileSystemException {
          // Windows can hold a file a moment longer.
        }
      });
      FlutterError.onError = report;
      expect(problems, isEmpty, reason: problems.join('\n'));
    }, timeout: const Timeout(Duration(minutes: 2)));
  }
}