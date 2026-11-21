import 'package:edora/core/security/password_hasher.dart';
import 'package:edora/core/security/permissions.dart';
import 'package:edora/core/utils/app_exceptions.dart';
import 'package:edora/core/utils/validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PasswordHasher', () {
    test('verifies the correct password and rejects others', () {
      final hash = PasswordHasher.create('Edora#2026', iterations: 1000);
      expect(hash.iterations, 1000);
      expect(PasswordHasher.verify('Edora#2026', hash), isTrue);
      expect(PasswordHasher.verify('edora#2026', hash), isFalse);
      expect(PasswordHasher.verify('', hash), isFalse);
    });

    test('never stores the plain password and salts every hash', () {
      final first = PasswordHasher.create('Edora#2026', iterations: 1000);
      final second = PasswordHasher.create('Edora#2026', iterations: 1000);
      expect(first.hash, isNot(contains('Edora')));
      expect(first.salt, isNot(equals(second.salt)));
      expect(first.hash, isNot(equals(second.hash)));
    });

    test('rejects an empty password', () {
      expect(() => PasswordHasher.create('', iterations: 1000), throwsArgumentError);
    });
  });

  group('Validators', () {
    test('required fields', () {
      expect(Validators.required('  '), isNotNull);
      expect(Validators.required('Ayesha'), isNull);
    });

    test('amounts accept Bangla digits, commas and a currency symbol', () {
      expect(Validators.parseAmount('৳ ১,২৫০.৫০'), 1250.5);
      expect(Validators.parseAmount('1,20,500'), 120500);
      expect(Validators.parseAmount('abc'), isNull);
      expect(Validators.amount('0'), isNotNull);
      expect(Validators.amount('0', allowZero: true), isNull);
      expect(Validators.amount('-5'), isNotNull);
    });

    test('integers and decimals', () {
      expect(Validators.integer('১২'), isNull);
      expect(Validators.integer('1.5'), isNotNull);
      expect(Validators.integer('5', min: 1, max: 10), isNull);
      expect(Validators.integer('11', min: 1, max: 10), isNotNull);
      expect(Validators.decimal('3.75', max: 4), isNull);
    });

    test('phone and email', () {
      expect(Validators.phone('০১৭１２৩৪৫৬৭৮'), isNull);
      expect(Validators.phone('123'), isNotNull);
      expect(Validators.email('office@edora.bd'), isNull);
      expect(Validators.email('invalid'), isNotNull);
      expect(Validators.email(''), isNull);
    });

    test('passwords need 8+ characters with a letter and a digit', () {
      expect(Validators.password('Edora2026'), isNull);
      expect(Validators.password('short1'), isNotNull);
      expect(Validators.password('onlyletters'), isNotNull);
      expect(Validators.passwordConfirmation('Edora2026', 'Edora2026'), isNull);
      expect(Validators.passwordConfirmation('Other2026', 'Edora2026'), isNotNull);
    });

    test('date order', () {
      expect(Validators.dateOrder(DateTime(2026, 1, 1), DateTime(2026, 12, 31)), isNull);
      expect(Validators.dateOrder(DateTime(2026, 12, 31), DateTime(2026, 1, 1)), isNotNull);
    });
  });

  group('AuthContext', () {
    test('system actor holds every permission', () {
      const actor = AuthContext.system();
      expect(actor.can(Perm.feesCollect), isTrue);
      expect(actor.isAdministrator, isTrue);
      expect(() => actor.require(Perm.usersManage), returnsNormally);
    });

    test('a teacher cannot collect fees and is refused at the data layer', () {
      const teacher = AuthContext(
        userId: 7,
        username: 'teacher1',
        fullName: 'Teacher',
        roleId: 2,
        roleCode: 'teacher',
        roleName: 'Teacher',
        permissions: <String>[Perm.studentsView, Perm.attendanceMark],
      );
      expect(teacher.can(Perm.attendanceMark), isTrue);
      expect(teacher.can(Perm.feesCollect), isFalse);
      expect(() => teacher.require(Perm.feesCollect), throwsA(isA<PermissionDeniedException>()));
      expect(teacher.canAny(<String>[Perm.feesCollect, Perm.attendanceMark]), isTrue);
    });
  });
}
