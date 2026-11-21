import '../../../core/constants/app_constants.dart';
import '../../../shared/models/finance.dart';
import '../../../shared/models/map_utils.dart';

/// Fee arithmetic shared by invoices, receipts, reports and unit tests.
abstract final class FeeCalculator {
  /// Applies all active discounts, never below zero and never above the base.
  static double totalDiscount(double amount, Iterable<FeeDiscount> discounts) {
    var total = 0.0;
    for (final discount in discounts) {
      total += discount.applyTo(amount);
    }
    return roundMoney(total.clamp(0, amount));
  }

  /// amount - discount + fine, rounded to paisa.
  static double payable({required double amount, double discount = 0, double fine = 0}) {
    return roundMoney(amount - discount + fine);
  }

  static double balance({required double payable, required double paid}) {
    final value = roundMoney(payable - paid);
    return value < 0.009 ? 0 : value;
  }

  /// Invoice status is derived, never typed by a human.
  static String statusFor({required double payable, required double paid, bool cancelled = false}) {
    if (cancelled) return StatusCodes.cancelled;
    if (payable <= 0) return StatusCodes.paid;
    if (paid <= 0) return StatusCodes.due;
    if (paid >= payable - 0.009) return StatusCodes.paid;
    return StatusCodes.partial;
  }

  /// Monthly invoices are labelled `YYYY-MM`, annual ones `YYYY`, one-time fees
  /// keep a stable label so the uniqueness constraint prevents duplicates.
  static String periodLabel(String frequency, DateTime reference) {
    switch (frequency) {
      case StatusCodes.monthly:
        return '${reference.year}-${reference.month.toString().padLeft(2, '0')}';
      case StatusCodes.annual:
        return '${reference.year}';
      default:
        return 'one-time';
    }
  }

  /// Due date inside the same month as [reference], clamped to the month length.
  static DateTime dueDate(DateTime reference, int dueDay) {
    final lastDay = DateTime(reference.year, reference.month + 1, 0).day;
    final day = dueDay.clamp(1, lastDay);
    return DateTime(reference.year, reference.month, day);
  }

  /// Amount to invoice for a single student, following class fee structure and
  /// any student-specific discount for that category.
  static double invoiceAmount({
    required double structureAmount,
    required Iterable<FeeDiscount> discounts,
  }) {
    final discount = totalDiscount(structureAmount, discounts);
    return payable(amount: structureAmount, discount: discount);
  }

  /// Guards against recording more than the outstanding balance.
  static bool isOverpayment({required double payable, required double alreadyPaid, required double incoming}) {
    return roundMoney(alreadyPaid + incoming) > roundMoney(payable) + 0.009;
  }

  /// Splits a payment across invoices is out of scope: a payment always belongs
  /// to one invoice, so this returns the outstanding amount for pre-filling.
  static double outstandingOf(FeeInvoice invoice) => invoice.balance;
}
