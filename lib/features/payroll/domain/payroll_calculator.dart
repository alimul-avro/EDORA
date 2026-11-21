import '../../../shared/models/finance.dart';
import '../../../shared/models/map_utils.dart';

/// Salary maths. Allowances, deductions and bonus are explicit inputs so the
/// calculation is testable and auditable.
abstract final class PayrollCalculator {
  static double allowances(SalaryStructure structure) => roundMoney(
        structure.houseAllowance +
            structure.transportAllowance +
            structure.medicalAllowance +
            structure.otherAllowance,
      );

  static double deductions(SalaryStructure structure) => roundMoney(
        structure.taxDeduction + structure.providentFund + structure.otherDeduction,
      );

  static double gross(SalaryStructure structure, {double bonus = 0}) =>
      roundMoney(structure.basic + allowances(structure) + bonus);

  static double net(SalaryStructure structure, {double bonus = 0}) {
    final value = gross(structure, bonus: bonus) - deductions(structure);
    return roundMoney(value < 0 ? 0 : value);
  }

  /// Net pay from already-stored payroll components (used when re-printing).
  static double netFromComponents({
    required double basic,
    required double allowances,
    required double deductions,
    required double bonus,
  }) {
    final value = basic + allowances + bonus - deductions;
    return roundMoney(value < 0 ? 0 : value);
  }
}
