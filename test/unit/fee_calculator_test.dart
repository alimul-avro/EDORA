import 'package:edora/core/constants/app_constants.dart';
import 'package:edora/features/fees/domain/fee_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('payable', () {
    test('subtracts discount and adds fine', () {
      expect(FeeCalculator.payable(amount: 1000, discount: 250), 750);
      expect(FeeCalculator.payable(amount: 1000, fine: 50), 1050);
      expect(FeeCalculator.payable(amount: 1000, discount: 100, fine: 25), 925);
    });

    test('rounds to two decimals', () {
      expect(FeeCalculator.payable(amount: 100.005), 100.01);
    });
  });

  group('balance', () {
    test('never shows a negative due', () {
      expect(FeeCalculator.balance(payable: 500, paid: 200), 300);
      expect(FeeCalculator.balance(payable: 500, paid: 500), 0);
      expect(FeeCalculator.balance(payable: 500, paid: 600), 0);
    });
  });

  group('status', () {
    test('is derived from payable and paid', () {
      expect(FeeCalculator.statusFor(payable: 500, paid: 0), StatusCodes.due);
      expect(FeeCalculator.statusFor(payable: 500, paid: 200), StatusCodes.partial);
      expect(FeeCalculator.statusFor(payable: 500, paid: 500), StatusCodes.paid);
      expect(FeeCalculator.statusFor(payable: 0, paid: 0), StatusCodes.paid);
      expect(FeeCalculator.statusFor(payable: 500, paid: 0, cancelled: true), StatusCodes.cancelled);
    });
  });

  group('period labels', () {
    test('monthly uses YYYY-MM, annual the year, one-time a stable label', () {
      final march = DateTime(2026, 3, 15);
      expect(FeeCalculator.periodLabel(StatusCodes.monthly, march), '2026-03');
      expect(FeeCalculator.periodLabel(StatusCodes.annual, march), '2026');
      expect(FeeCalculator.periodLabel(StatusCodes.oneTime, march), 'one-time');
    });
  });

  test('due date clamps to the month length', () {
    expect(FeeCalculator.dueDate(DateTime(2026, 2, 1), 31), DateTime(2026, 2, 28));
    expect(FeeCalculator.dueDate(DateTime(2024, 2, 1), 31), DateTime(2024, 2, 29));
    expect(FeeCalculator.dueDate(DateTime(2026, 4, 1), 10), DateTime(2026, 4, 10));
  });

  group('overpayment guard', () {
    test('rejects paying more than the outstanding balance', () {
      expect(
        FeeCalculator.isOverpayment(payable: 500, alreadyPaid: 200, incoming: 300),
        isFalse,
      );
      expect(
        FeeCalculator.isOverpayment(payable: 500, alreadyPaid: 200, incoming: 301),
        isTrue,
      );
      expect(
        FeeCalculator.isOverpayment(payable: 500, alreadyPaid: 500, incoming: 1),
        isTrue,
      );
    });
  });
}
