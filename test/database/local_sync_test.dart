import 'dart:io';
import 'dart:math';

import 'package:edora/core/database/app_database.dart';
import 'package:edora/core/database/edora_sync.dart';
import 'package:edora/core/database/seed.dart';
import 'package:edora/core/local_sync/local_sync.dart';
import 'package:edora/core/local_sync/local_sync_widgets.dart';
import 'package:edora/core/security/permissions.dart';
import 'package:edora/core/services/audit_service.dart';
import 'package:edora/core/services/settings_service.dart';
import 'package:edora/core/utils/app_exceptions.dart';
import 'package:edora/features/academics/data/academics_repository.dart';
import 'package:edora/features/attendance/data/attendance_repository.dart';
import 'package:edora/features/authentication/data/auth_repository.dart';
import 'package:edora/features/examinations/data/examinations_repository.dart';
import 'package:edora/features/fees/data/fees_repository.dart';
import 'package:edora/features/students/data/students_repository.dart';
import 'package:edora/shared/models/attendance.dart';
import 'package:edora/shared/models/examination.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _Device {
  _Device(this.phone, this.port);
  final bool phone;
  final int port;
  final Directory dir = Directory.systemTemp.createTempSync('edora_sync');
  late final AppDatabase db;
  late final LocalSync sync;
  late final AuditService audit = AuditService(db);
  late final SettingsRepository settings = SettingsRepository(db);
  late final AuthRepository auth = AuthRepository(db, audit, settings, hashIterations: 1000);
  late final AcademicsRepository academics = AcademicsRepository(db, audit);
  late final StudentsRepository students = StudentsRepository(db, audit);
  late final FeesRepository fees = FeesRepository(db, audit);
  late final AttendanceRepository attendance = AttendanceRepository(db, audit);
  late final ExaminationsRepository exams = ExaminationsRepository(db, audit);

  Future<void> open() async {
    // Not the one database that "in memory" would share.
    db = await AppDatabase.open(path: '${dir.path}/edora.db', factory: databaseFactoryFfi);
    await SeedData.ensure(db.db);
    sync = edoraSync(db, directory: () async => dir, testNetwork: true, isPhone: phone, port: port);
  }

  Future<int> id(String table, String where) async =>
      (await db.raw('SELECT id FROM $table WHERE $where')).single['id']! as int;
  Future<int> count(String table) => db.count('SELECT COUNT(*) FROM $table');

  Future<void> setup(String admin, String password, String school) => auth.completeFirstRun(
        username: admin,
        password: password,
        fullName: admin,
        schoolName: school,
      );

  Future<int> student(String name, int roll) async => students.create(
        actor,
        StudentDraft(
          fullName: name,
          sessionId: (await academics.currentSession())!.id,
          classId: await id('classes', "name = 'Class 6'"),
          sectionId: await id('sections', "name = 'A'"),
          rollNo: roll,
          admissionDate: DateTime(2026, 7, 1),
          guardian: GuardianDraft(fullName: 'Parent of $name', relation: 'father', phone: '01700000000'),
        ),
      );

  Future<void> school() async {
    final int c = await academics.saveClass(actor, name: 'Class 6', code: 'C6', levelOrder: 6);
    await academics.saveSection(actor, classId: c, name: 'A');
  }

  Future<void> july() async {
    final int session = (await academics.currentSession())!.id, c = await id('classes', "name = 'Class 6'");
    await fees.generateInvoices(
      actor,
      sessionId: session,
      classId: c,
      categoryId: await id('fee_categories', "name = 'Tuition Fee'"),
      periodLabel: '2026-07',
      dueDate: DateTime(2026, 7, 10),
    );
  }

  Future<void> pay(double amount) async => fees.collectPayment(
        actor,
        invoiceId: (await fees.invoices()).single.id,
        amount: amount,
        method: 'cash',
        paidOn: DateTime(2026, 7, 5),
        clientToken: '$phone $amount',
      );

  /// Marks attendance for 2 July as the attendance screen does: only what differs from [loaded].
  Future<List<AttendanceEntry>> sheet() async => attendance.studentSheet(
        sessionId: (await academics.currentSession())!.id,
        sectionId: await id('sections', "name = 'A'"),
        date: DateTime(2026, 7, 2),
      );
  Future<void> mark(List<AttendanceEntry> loaded, Map<String, String> statuses) async => attendance.saveStudentAttendance(
        actor,
        date: DateTime(2026, 7, 2),
        entries: AttendanceEntry.changed(loaded, <AttendanceEntry>[
          for (final e in loaded) e.copyWith(status: statuses[e.name]),
        ]),
        allowCorrection: true,
      );
  Future<Map<String, String?>> marked() async => <String, String?>{for (final e in await sheet()) e.name: e.status};

  Future<void> grade(String subject, Map<String, double> marks) async => exams.saveMarks(
        actor,
        examId: await id('examinations', "name = 'First Term'"),
        entries: <MarkEntry>[
          for (final MapEntry(:key, :value) in marks.entries)
            MarkEntry(
              studentId: await id('students', "full_name = '$key'"),
              subjectId: await id('subjects', "name = '$subject'"),
              marks: value,
            ),
        ],
      );

  Future<void> close() async {
    sync.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await db.close();
    dir.deleteSync(recursive: true);
  }
}

const AuthContext actor = AuthContext.system();

Future<void> _until(Future<bool> Function() ok) async {
  final DateTime end = DateTime.now().add(const Duration(seconds: 12));
  while (!await ok()) {
    if (DateTime.now().isAfter(end)) fail('timed out');
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

/// Free for TCP and UDP. Windows keeps whole ranges of ports for itself, for each of the two apart.
Future<int> _freePort() async {
  for (int wanted = 0;; wanted = 20000 + Random().nextInt(20000)) {
    int port = wanted;
    try {
      final ServerSocket tcp = await ServerSocket.bind('127.0.0.1', wanted);
      port = tcp.port;
      await tcp.close();
      (await RawDatagramSocket.bind('127.0.0.1', port, reuseAddress: false)).close();
      return port;
    } on SocketException catch (e) {
      debugPrint('Port $port is not free: ${e.osError}');
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  AppDatabase.initFfi();
  late _Device pc, phone;
  setUp(() async {
    final int port = await _freePort();
    pc = _Device(false, port);
    phone = _Device(true, port);
    await pc.open();
    await phone.open();
  });
  tearDown(() async {
    await phone.close();
    await pc.close();
  });

  Future<void> connect() async {
    await pc.sync.setOn(true);
    await phone.sync.setOn(true);
    pc.sync.onAsk = (ask) => ask.allow();
    await pc.sync.setOpen(true);
    await phone.sync.look();
    await phone.sync.connect(phone.sync.nearby.single, (_) async => true);
  }

  Future<void> consistent() async {
    for (final _Device d in <_Device>[pc, phone]) {
      expect(await d.db.raw('PRAGMA foreign_key_check'), isEmpty);
      expect(await d.count('sync_pending'), 0);
    }
  }

  test('a school that two devices set up becomes one school', () async {
    await pc.setup('admin', 'password1', 'High School');
    await phone.setup('admin', 'password2', 'Phone School');
    final AuthContext teacher = await phone.auth.signIn(username: 'admin', password: 'password2');
    await phone.auth.createUser(
      teacher,
      UserDraft(username: 'rina', fullName: 'Rina', roleId: await phone.id('roles', "code = 'teacher'"), password: 'password3'),
    );
    for (final _Device d in <_Device>[pc, phone]) {
      await d.school();
      // Both have the number 1, and only the second in which they were made says that they differ.
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      await d.student('Student of ${d.phone ? 'phone' : 'pc'}', d.phone ? 2 : 1);
    }
    await connect();
    for (final _Device d in <_Device>[pc, phone]) {
      await _until(() async => await d.count('students') == 2 && await d.count('enrollments') == 2 && await d.count('users') == 2);
      expect(<int>[await d.count('classes'), await d.count('sections'), await d.count('academic_sessions')], <int>[1, 1, 1]);
      expect(<int>[await d.count('roles'), await d.count('grade_scales')], <int>[5, 12]);
      expect(await d.db.count('SELECT COUNT(DISTINCT student_uid) FROM students'), 2);
      expect((await d.settings.load()).schoolName, 'High School');
      // The password of the PC counts for the name that both had, and the account of the phone works on both.
      await d.auth.signIn(username: 'admin', password: 'password1');
      await expectLater(d.auth.signIn(username: 'admin', password: 'password2'), throwsA(isA<AuthException>()));
      expect((await d.auth.signIn(username: 'rina', password: 'password3')).roleCode, 'teacher');
    }
    await consistent();
    // A disabled account loses its session on the other device.
    final int rina = await phone.id('users', "username = 'rina'");
    expect(await phone.auth.restoreSession(), isNotNull);
    await pc.auth.setUserActive(actor, await pc.id('users', "username = 'rina'"), false);
    await _until(() async => await phone.db.count('SELECT is_active FROM users WHERE id = $rina') == 0);
    expect(await phone.auth.restoreSession(), isNull);
  });

  test('fees of two devices add up, and a month is invoiced once', () async {
    await pc.setup('admin', 'password1', 'High School');
    await pc.school();
    await pc.student('Ayesha', 1);
    Future<void> price(double amount) async => pc.fees.saveStructure(
          actor,
          sessionId: (await pc.academics.currentSession())!.id,
          classId: await pc.id('classes', "name = 'Class 6'"),
          categoryId: await pc.id('fee_categories', "name = 'Tuition Fee'"),
          amount: amount,
        );
    await price(400);
    await connect();
    await _until(() async => await phone.count('fee_structures') == 1 && await phone.count('enrollments') == 1);
    await price(500); // Replaces the row under a new number.
    await _until(() async => await phone.db.count('SELECT COUNT(*) FROM fee_structures WHERE amount = 500') == 1);
    expect(await phone.count('fee_structures'), 1);

    await phone.sync.setOn(false);
    for (final _Device d in <_Device>[pc, phone]) {
      await d.july();
      await d.pay(d.phone ? 150 : 200);
    }
    await phone.sync.setOn(true);
    for (final _Device d in <_Device>[pc, phone]) {
      await _until(() async => await d.count('fee_payments') == 2 && (await d.fees.invoices()).single.paidAmount == 350);
      expect((await d.fees.invoices()).single.status, 'partial');
      expect(await d.db.count('SELECT COUNT(DISTINCT receipt_no) FROM fee_payments'), 2);
    }
    await expectLater(phone.pay(151), throwsA(isA<ValidationException>()));
    await consistent();
  });

  test('several teachers work on their own phones, also offline, and nothing gets lost', () async {
    final _Device second = _Device(true, pc.port);
    await second.open();
    addTearDown(second.close);
    final List<_Device> all = <_Device>[pc, phone, second];
    Future<void> everywhere(Future<bool> Function(_Device d) ok) async {
      for (final _Device d in all) {
        await _until(() => ok(d));
      }
    }

    await pc.setup('admin', 'password1', 'High School');
    await pc.school();
    await pc.student('Ayesha', 1);
    await pc.student('Tanvir', 2);
    final int session = (await pc.academics.currentSession())!.id, c = await pc.id('classes', "name = 'Class 6'");
    final int exam = await pc.exams.create(actor, name: 'First Term', sessionId: session, classId: c);
    for (final String subject in <String>['Bangla', 'English']) {
      await pc.exams.addSchedule(
        actor,
        examId: exam,
        subjectId: await pc.academics.saveSubject(actor, name: subject, classId: c),
        classId: c,
        fullMark: 100,
        passMark: 33,
      );
    }
    await connect();
    await second.sync.setOn(true);
    await second.sync.look();
    await second.sync.connect(second.sync.nearby.single, (_) async => true);
    expect(pc.sync.devices, hasLength(2));
    await everywhere((d) async => await d.count('exam_schedules') == 2 && await d.count('enrollments') == 2);

    // Both teachers are away from the school's network.
    await phone.sync.setOn(false);
    await second.sync.setOn(false);
    await phone.mark(await phone.sheet(), <String, String>{'Ayesha': 'present'});
    await second.mark(await second.sheet(), <String, String>{'Tanvir': 'absent'});
    await phone.grade('Bangla', <String, double>{'Ayesha': 80, 'Tanvir': 70});
    await second.grade('English', <String, double>{'Ayesha': 60, 'Tanvir': 50});
    await phone.student('Rafi', 3);
    await second.student('Nila', 4);
    await phone.sync.setOn(true);
    await second.sync.setOn(true);
    await everywhere((d) async => await d.count('students') == 4 && await d.count('enrollments') == 4 && await d.count('results') == 4);
    await everywhere((d) async {
      final Map<String, String?> m = await d.marked();
      return m['Ayesha'] == 'present' && m['Tanvir'] == 'absent';
    });
    for (final _Device d in all) {
      expect(await d.db.count('SELECT COUNT(DISTINCT student_uid) FROM students'), 4);
      expect(await d.db.count('SELECT SUM(marks_obtained) FROM results'), 260);
    }

    // The second teacher corrects one student on a sheet from before the first one's correction.
    final List<AttendanceEntry> old = await second.sheet();
    await phone.mark(await phone.sheet(), <String, String>{'Ayesha': 'late'});
    await everywhere((d) async => (await d.marked())['Ayesha'] == 'late');
    await second.mark(old, <String, String>{'Tanvir': 'leave'});
    await everywhere((d) async => (await d.marked())['Tanvir'] == 'leave');
    for (final _Device d in all) {
      expect((await d.marked())['Ayesha'], 'late');
      expect(await d.db.raw('PRAGMA foreign_key_check'), isEmpty);
      expect(await d.count('sync_pending'), 0);
    }
  });
  test('a phone stays connected in the background and tells what arrived', () async {
    await pc.setup('admin', 'password1', 'High School');
    await connect();
    await Future<void>.delayed(const Duration(seconds: 2));
    phone.sync.news.value = null;
    phone.sync.didChangeAppLifecycleState(AppLifecycleState.paused);
    await pc.school();
    await _until(() async => phone.sync.news.value != null);
    expect(phone.sync.news.value!.from, pc.sync.deviceName);
    expect(await phone.count('classes'), 1);
  });

  testWidgets('the section fits a narrow phone', (WidgetTester t) async {
    t.view.physicalSize = const Size(340, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(home: Scaffold(body: SingleChildScrollView(child: LocalSyncSettings(phone.sync, bengali: true)))),
    );
    expect(t.widget<Switch>(find.byType(Switch)).value, isFalse);
    expect(t.takeException(), isNull);
  });
}
