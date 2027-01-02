import 'dart:typed_data';

import 'package:edora/core/constants/app_constants.dart';
import 'package:edora/core/database/app_database.dart';
import 'package:edora/core/database/migrations.dart';
import 'package:edora/core/database/seed.dart';
import 'package:edora/core/security/permissions.dart';
import 'package:edora/core/services/audit_service.dart';
import 'package:edora/core/services/backup_service.dart';
import 'package:edora/core/services/settings_service.dart';
import 'package:edora/core/utils/app_exceptions.dart';
import 'package:edora/features/academics/data/academics_repository.dart';
import 'package:edora/features/attendance/data/attendance_repository.dart';
import 'package:edora/features/authentication/data/auth_repository.dart';
import 'package:edora/features/examinations/data/examinations_repository.dart';
import 'package:edora/features/fees/data/fees_repository.dart';
import 'package:edora/features/results/data/results_repository.dart';
import 'package:edora/features/students/data/students_repository.dart';
import 'package:edora/shared/models/attendance.dart';
import 'package:edora/shared/models/examination.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// End-to-end data-layer workflow across the real SQLite schema:
/// session → class/section → student → attendance → exam → marks → results →
/// fee structure → invoice → payment → backup archive.
void main() {
  const actor = AuthContext.system();
  late AppDatabase db;
  late AcademicsRepository academics;
  late StudentsRepository students;
  late AttendanceRepository attendance;
  late ExaminationsRepository examinations;
  late ResultsRepository results;
  late FeesRepository fees;

  setUpAll(AppDatabase.initFfi);

  setUp(() async {
    db = await AppDatabase.open(inMemory: true, factory: databaseFactoryFfi);
    final audit = AuditService(db);
    academics = AcademicsRepository(db, audit);
    students = StudentsRepository(db, audit);
    attendance = AttendanceRepository(db, audit);
    examinations = ExaminationsRepository(db, audit);
    results = ResultsRepository(db);
    fees = FeesRepository(db, audit);
  });

  tearDown(() async {
    await db.db.close();
  });

  Future<({int sessionId, int classId, int sectionId, int subjectId, int studentId})> seedSchool() async {
    final sessionId = await academics.createSession(
      actor,
      name: '2026-2027',
      startDate: DateTime(2026, 1, 1),
      endDate: DateTime(2026, 12, 31),
      makeCurrent: true,
    );
    final classId = await academics.saveClass(actor, name: 'Class 6', code: 'C6', levelOrder: 6);
    final sectionId = await academics.saveSection(actor, classId: classId, name: 'A', capacity: 40);
    final subjectId = await academics.saveSubject(actor, name: 'Bangla', classId: classId);
    final studentId = await students.create(
      actor,
      StudentDraft(
        fullName: 'Ayesha Rahman',
        sessionId: sessionId,
        classId: classId,
        sectionId: sectionId,
        rollNo: 1,
        admissionDate: DateTime(2026, 1, 2),
        guardian: const GuardianDraft(fullName: 'Mr Rahman', relation: 'father', phone: '01712345678'),
      ),
    );
    return (sessionId: sessionId, classId: classId, sectionId: sectionId, subjectId: subjectId, studentId: studentId);
  }

  group('schema', () {
    test('creates the current schema version with foreign keys enabled', () async {
      final version = await db.raw('PRAGMA user_version');
      expect(version.first.values.first, AppMigrations.currentVersion);
      final fk = await db.raw('PRAGMA foreign_keys');
      expect(fk.first.values.first, 1);
      final tables = await db.raw("SELECT name FROM sqlite_master WHERE type = 'table'");
      final names = tables.map((row) => '${row['name']}').toSet();
      expect(
        names,
        containsAll(<String>['students', 'enrollments', 'fee_invoices', 'fee_payments', 'results', 'audit_logs']),
      );
    });
  });

  group('academics and students', () {
    test('session, class, section, subject and student are persisted', () async {
      final ids = await seedSchool();
      final current = await academics.currentSession();
      expect(current?.name, '2026-2027');
      expect((await academics.classes()).single.sections.single.name, 'A');
      expect((await academics.subjects(classId: ids.classId)).single.name, 'Bangla');

      final student = await students.byId(ids.studentId);
      expect(student?.fullName, 'Ayesha Rahman');
      expect(student?.className, 'Class 6');
      expect(student?.studentUid, isNotEmpty);
      final guardians = await students.guardiansOf(ids.studentId);
      expect(guardians.single.fullName, 'Mr Rahman');
    });

    test('unique constraints prevent two sections with the same name in a class', () async {
      final classId = await academics.saveClass(actor, name: 'Class 7', code: 'C7');
      await academics.saveSection(actor, classId: classId, name: 'A');
      await expectLater(
        academics.saveSection(actor, classId: classId, name: 'A'),
        throwsA(isA<AppException>()),
      );
    });

    test('foreign keys reject orphan rows', () async {
      await expectLater(
        db.db.execute(
          "INSERT INTO grade_scales (system_id, grade, min_percent, max_percent, gpa) VALUES (999999, 'A', 80, 100, 5)",
        ),
        throwsA(isA<DatabaseException>()),
      );
    });

    test('archiving a student keeps financial history', () async {
      final ids = await seedSchool();
      final categoryId = await fees.saveCategory(actor, name: 'Tuition');
      await fees.saveStructure(actor, sessionId: ids.sessionId, classId: ids.classId, categoryId: categoryId, amount: 500);
      await fees.generateInvoices(
        actor,
        sessionId: ids.sessionId,
        classId: ids.classId,
        categoryId: categoryId,
        periodLabel: '2026-01',
        dueDate: DateTime(2026, 1, 10),
      );
      await students.archive(actor, ids.studentId);
      final student = await students.byId(ids.studentId);
      expect(student?.status, 'archived');
      final invoices = await fees.invoices(sessionId: ids.sessionId);
      expect(invoices, isNotEmpty);
      expect(invoices.single.studentId, ids.studentId);
    });
  });

  group('attendance', () {
    test('records a sheet and refuses accidental duplicates', () async {
      final ids = await seedSchool();
      // A class teacher may mark attendance but may not correct a past sheet.
      const marker = AuthContext(
        userId: 0,
        username: 'teacher1',
        fullName: 'Class Teacher',
        roleId: 0,
        roleCode: 'teacher',
        roleName: 'Teacher',
        permissions: <String>[Perm.attendanceView, Perm.attendanceMark],
      );
      final entries = <AttendanceEntry>[
        AttendanceEntry(personId: ids.studentId, name: 'Ayesha Rahman', status: 'present'),
      ];
      final saved = await attendance.saveStudentAttendance(
        marker,
        date: DateTime(2026, 2, 2),
        entries: entries,
        allowCorrection: false,
      );
      expect(saved, 1);

      await expectLater(
        attendance.saveStudentAttendance(marker, date: DateTime(2026, 2, 2), entries: entries, allowCorrection: false),
        throwsA(isA<ConflictException>()),
      );

      final corrected = await attendance.saveStudentAttendance(
        actor,
        date: DateTime(2026, 2, 2),
        entries: <AttendanceEntry>[
          AttendanceEntry(personId: ids.studentId, name: 'Ayesha Rahman', status: 'late'),
        ],
        allowCorrection: true,
      );
      expect(corrected, 1);

      final sheet = await attendance.studentSheet(
        sessionId: ids.sessionId,
        sectionId: ids.sectionId,
        date: DateTime(2026, 2, 2),
      );
      expect(sheet.single.status, 'late');
    });

    test('monthly summary aggregates statuses', () async {
      final ids = await seedSchool();
      for (final day in <int>[2, 3]) {
        await attendance.saveStudentAttendance(
          actor,
          date: DateTime(2026, 2, day),
          entries: <AttendanceEntry>[
            AttendanceEntry(personId: ids.studentId, name: 'Ayesha Rahman', status: day == 3 ? 'absent' : 'present'),
          ],
          allowCorrection: true,
        );
      }
      final rows = await attendance.monthlyReport(
        sessionId: ids.sessionId,
        sectionId: ids.sectionId,
        month: DateTime(2026, 2),
      );
      expect(rows.single.present, 1);
      expect(rows.single.absent, 1);
      expect(rows.single.ratio, 0.5);
    });
  });

  group('examinations and results', () {
    test('marks entry produces a graded, ranked result', () async {
      final ids = await seedSchool();
      final mathId = await academics.saveSubject(actor, name: 'Mathematics', classId: ids.classId);
      final examId = await examinations.create(
        actor,
        name: 'First Term',
        sessionId: ids.sessionId,
        classId: ids.classId,
        startDate: DateTime(2026, 4, 1),
        endDate: DateTime(2026, 4, 5),
      );
      for (final subjectId in <int>[ids.subjectId, mathId]) {
        await examinations.addSchedule(
          actor,
          examId: examId,
          subjectId: subjectId,
          classId: ids.classId,
          examDate: DateTime(2026, 4, 2),
          fullMark: 100,
          passMark: 33,
        );
      }
      final saved = await examinations.saveMarks(
        actor,
        examId: examId,
        entries: <MarkEntry>[
          MarkEntry(studentId: ids.studentId, subjectId: ids.subjectId, marks: 80),
          MarkEntry(studentId: ids.studentId, subjectId: mathId, marks: 90),
        ],
      );
      expect(saved, 2);

      final computed = await results.forExam(examId: examId);
      expect(computed.single.totalMarks, 170);
      expect(computed.single.percentage, 85);
      expect(computed.single.grade, 'A+');
      expect(computed.single.position, 1);
    });

    test("the marks sheet lists the examination's own class", () async {
      final ids = await seedSchool();
      final otherClass = await academics.saveClass(actor, name: 'Class 7', code: 'C7', levelOrder: 7);
      final otherSection = await academics.saveSection(actor, classId: otherClass, name: 'A', capacity: 40);
      await students.create(
        actor,
        StudentDraft(
          fullName: 'Tanvir Hasan',
          sessionId: ids.sessionId,
          classId: otherClass,
          sectionId: otherSection,
          rollNo: 1,
          admissionDate: DateTime(2026, 1, 2),
        ),
      );
      Future<List<String>> names(int? classId) async {
        final exam = await examinations.create(actor, name: 'Exam $classId', sessionId: ids.sessionId, classId: classId);
        return <String>[
          for (final s in (await examinations.marksSheet(examId: exam)).students) '${s.fullName}, ${s.classLabel}',
        ];
      }

      expect(await names(ids.classId), <String>['Ayesha Rahman, Class 6 · A']);
      expect(await names(null), <String>['Ayesha Rahman, Class 6 · A', 'Tanvir Hasan, Class 7 · A']);
    });

    test('marks above the full mark are rejected', () async {
      final ids = await seedSchool();
      final examId = await examinations.create(actor, name: 'Mid Term', sessionId: ids.sessionId);
      await examinations.addSchedule(actor, examId: examId, subjectId: ids.subjectId, fullMark: 100, passMark: 33);
      await expectLater(
        examinations.saveMarks(
          actor,
          examId: examId,
          entries: <MarkEntry>[MarkEntry(studentId: ids.studentId, subjectId: ids.subjectId, marks: 120)],
        ),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  group('fees', () {
    Future<({int sessionId, int categoryId, List<int> invoiceIds})> seedInvoices() async {
      final ids = await seedSchool();
      final categoryId = await fees.saveCategory(actor, name: 'Tuition', frequency: 'monthly');
      await fees.saveStructure(
        actor,
        sessionId: ids.sessionId,
        classId: ids.classId,
        categoryId: categoryId,
        amount: 1000,
        dueDay: 10,
      );
      await fees.generateInvoices(
        actor,
        sessionId: ids.sessionId,
        classId: ids.classId,
        categoryId: categoryId,
        periodLabel: '2026-01',
        dueDate: DateTime(2026, 1, 10),
      );
      final invoices = await fees.invoices(sessionId: ids.sessionId);
      return (sessionId: ids.sessionId, categoryId: categoryId, invoiceIds: invoices.map((i) => i.id).toList());
    }

    test('invoice generation is idempotent per student and period', () async {
      final seeded = await seedInvoices();
      expect(seeded.invoiceIds, hasLength(1));
      final structure = (await fees.structures(seeded.sessionId)).single;
      final again = await fees.generateInvoices(
        actor,
        sessionId: seeded.sessionId,
        classId: structure.classId,
        categoryId: seeded.categoryId,
        periodLabel: '2026-01',
        dueDate: DateTime(2026, 1, 10),
      );
      expect(again.created, 0);
      expect(again.skipped, 1);
    });

    test('payments update the balance, reject duplicates and overpayment', () async {
      final seeded = await seedInvoices();
      final invoiceId = seeded.invoiceIds.single;
      final first = await fees.collectPayment(
        actor,
        invoiceId: invoiceId,
        amount: 400,
        method: 'cash',
        paidOn: DateTime(2026, 1, 5),
        clientToken: 'token-1',
      );
      expect(first.receiptNo, isNotEmpty);

      var invoice = await fees.invoiceById(invoiceId);
      expect(invoice?.paidAmount, 400);
      expect(invoice?.status, 'partial');
      expect(invoice?.balance, 600);

      await expectLater(
        fees.collectPayment(
          actor,
          invoiceId: invoiceId,
          amount: 100,
          method: 'cash',
          paidOn: DateTime(2026, 1, 5),
          clientToken: 'token-1',
        ),
        throwsA(isA<ConflictException>()),
      );

      await expectLater(
        fees.collectPayment(
          actor,
          invoiceId: invoiceId,
          amount: 700,
          method: 'cash',
          paidOn: DateTime(2026, 1, 5),
          clientToken: 'token-2',
        ),
        throwsA(isA<ValidationException>()),
      );

      await fees.collectPayment(
        actor,
        invoiceId: invoiceId,
        amount: 600,
        method: 'bkash',
        paidOn: DateTime(2026, 1, 6),
        clientToken: 'token-3',
      );
      invoice = await fees.invoiceById(invoiceId);
      expect(invoice?.status, 'paid');
      expect(invoice?.balance, 0);

      final summary = await fees.summary(from: DateTime(2026, 1, 1), to: DateTime(2026, 1, 31));
      expect(summary.collected, 1000);
      expect(summary.outstanding, 0);
    });

    test('a reversed payment restores the outstanding balance', () async {
      final seeded = await seedInvoices();
      final invoiceId = seeded.invoiceIds.single;
      final payment = await fees.collectPayment(
        actor,
        invoiceId: invoiceId,
        amount: 500,
        method: 'cash',
        paidOn: DateTime(2026, 1, 5),
        clientToken: 'reverse-token',
      );
      await fees.reversePayment(actor, payment.id, reason: 'wrong student');
      final invoice = await fees.invoiceById(invoiceId);
      expect(invoice?.paidAmount, 0);
      expect(invoice?.status, 'due');
    });
  });

  group('backup archive', () {
    test('builds a checksummed archive that parses back', () {
      final payload = Uint8List.fromList(utf8Bytes('SQLite format 3 fake database payload'));
      final bytes = BackupArchive.build(
        databaseBytes: payload,
        schemaVersion: AppInfo.schemaVersion,
        counts: <String, int>{'students': 1},
        attachments: <String, Uint8List>{'photos/a.jpg': Uint8List.fromList(<int>[1, 2, 3])},
      );
      final parsed = BackupArchive.parse(bytes);
      expect(parsed.manifest.schemaVersion, AppInfo.schemaVersion);
      expect(parsed.manifest.counts['students'], 1);
      expect(parsed.manifest.attachments, 1);
      expect(parsed.databaseBytes, payload);
      expect(parsed.attachments['photos/a.jpg'], <int>[1, 2, 3]);
    });

    test('detects a corrupted archive', () {
      expect(
        () => BackupArchive.parse(Uint8List.fromList(<int>[0, 1, 2, 3, 4])),
        throwsA(isA<BackupException>()),
      );
    });
  });

  group('authentication lifecycle', () {
    test('first-run setup, sign-out without deadlock, and sign-in persist cleanly', () async {
      await SeedData.ensure(db.db);
      final settings = SettingsRepository(db);
      final auth = AuthRepository(db, AuditService(db), settings, hashIterations: 100);
      expect(await auth.needsSetup, isTrue);

      final ctx = await auth.completeFirstRun(
        username: 'admin',
        password: 'Password1',
        fullName: 'Head Admin',
        schoolName: 'Test School',
      );
      expect(await auth.needsSetup, isFalse);
      expect((await auth.restoreSession())?.username, 'admin');

      await auth.signOut(ctx);
      expect(await auth.restoreSession(), isNull);

      final signedIn = await auth.signIn(username: 'admin', password: 'Password1');
      expect(signedIn.username, 'admin');
      expect((await auth.restoreSession())?.userId, signedIn.userId);
    });
  });
}

List<int> utf8Bytes(String value) => value.codeUnits;
