import 'package:flutter/foundation.dart';

import 'map_utils.dart';

@immutable
class FeeCategory {
  const FeeCategory({
    required this.id,
    required this.name,
    required this.frequency,
    this.description,
    this.isActive = true,
  });

  final int id;
  final String name;
  final String frequency;
  final String? description;
  final bool isActive;

  factory FeeCategory.fromMap(Map<String, Object?> map) => FeeCategory(
        id: asInt(map['id']),
        name: asString(map['name']),
        frequency: asString(map['frequency'], 'monthly'),
        description: asStringOrNull(map['description']),
        isActive: asBool(map['is_active'], fallback: true),
      );
}

@immutable
class FeeStructure {
  const FeeStructure({
    required this.id,
    required this.sessionId,
    required this.classId,
    required this.categoryId,
    required this.amount,
    this.dueDay = 10,
    this.className,
    this.categoryName,
    this.frequency,
  });

  final int id;
  final int sessionId;
  final int classId;
  final int categoryId;
  final double amount;
  final int dueDay;
  final String? className;
  final String? categoryName;
  final String? frequency;

  factory FeeStructure.fromMap(Map<String, Object?> map) => FeeStructure(
        id: asInt(map['id']),
        sessionId: asInt(map['session_id']),
        classId: asInt(map['class_id']),
        categoryId: asInt(map['fee_category_id']),
        amount: asDouble(map['amount']),
        dueDay: asInt(map['due_day'], 10),
        className: asStringOrNull(map['class_name']),
        categoryName: asStringOrNull(map['category_name']),
        frequency: asStringOrNull(map['frequency']),
      );
}

@immutable
class FeeInvoice {
  const FeeInvoice({
    required this.id,
    required this.invoiceNo,
    required this.studentId,
    required this.sessionId,
    required this.title,
    required this.amount,
    required this.paidAmount,
    required this.status,
    required this.dueDate,
    this.feeCategoryId,
    this.periodLabel,
    this.discount = 0,
    this.fine = 0,
    this.note,
    this.studentName,
    this.studentUid,
    this.className,
    this.sectionName,
    this.categoryName,
    this.createdAt,
  });

  final int id;
  final String invoiceNo;
  final int studentId;
  final int sessionId;
  final String title;
  final double amount;
  final double paidAmount;
  final String status;
  final DateTime dueDate;
  final int? feeCategoryId;
  final String? periodLabel;
  final double discount;
  final double fine;
  final String? note;
  final String? studentName;
  final String? studentUid;
  final String? className;
  final String? sectionName;
  final String? categoryName;
  final DateTime? createdAt;

  /// Amount the student actually owes for this invoice.
  double get payable => roundMoney(amount - discount + fine);

  double get balance => roundMoney(payable - paidAmount);

  bool get isFullyPaid => balance <= 0.009;

  bool get isOverdue => !isFullyPaid && dueDate.isBefore(DateTime.now());

  factory FeeInvoice.fromMap(Map<String, Object?> map) => FeeInvoice(
        id: asInt(map['id']),
        invoiceNo: asString(map['invoice_no']),
        studentId: asInt(map['student_id']),
        sessionId: asInt(map['session_id']),
        title: asString(map['title']),
        amount: asDouble(map['amount']),
        paidAmount: asDouble(map['paid_amount']),
        status: asString(map['status'], 'due'),
        dueDate: asDate(map['due_date']) ?? DateTime.now(),
        feeCategoryId: asIntOrNull(map['fee_category_id']),
        periodLabel: asStringOrNull(map['period_label']),
        discount: asDouble(map['discount']),
        fine: asDouble(map['fine']),
        note: asStringOrNull(map['note']),
        studentName: asStringOrNull(map['student_name']),
        studentUid: asStringOrNull(map['student_uid']),
        className: asStringOrNull(map['class_name']),
        sectionName: asStringOrNull(map['section_name']),
        categoryName: asStringOrNull(map['category_name']),
        createdAt: asDateTime(map['created_at']),
      );
}

@immutable
class FeePayment {
  const FeePayment({
    required this.id,
    required this.receiptNo,
    required this.invoiceId,
    required this.studentId,
    required this.amount,
    required this.method,
    required this.paidOn,
    this.reference,
    this.note,
    this.isReversed = false,
    this.studentName,
    this.invoiceNo,
    this.invoiceTitle,
    this.receivedBy,
  });

  final int id;
  final String receiptNo;
  final int invoiceId;
  final int studentId;
  final double amount;
  final String method;
  final DateTime paidOn;
  final String? reference;
  final String? note;
  final bool isReversed;
  final String? studentName;
  final String? invoiceNo;
  final String? invoiceTitle;
  final String? receivedBy;

  factory FeePayment.fromMap(Map<String, Object?> map) => FeePayment(
        id: asInt(map['id']),
        receiptNo: asString(map['receipt_no']),
        invoiceId: asInt(map['invoice_id']),
        studentId: asInt(map['student_id']),
        amount: asDouble(map['amount']),
        method: asString(map['method'], 'cash'),
        paidOn: asDate(map['paid_on']) ?? DateTime.now(),
        reference: asStringOrNull(map['reference']),
        note: asStringOrNull(map['note']),
        isReversed: asBool(map['is_reversed']),
        studentName: asStringOrNull(map['student_name']),
        invoiceNo: asStringOrNull(map['invoice_no']),
        invoiceTitle: asStringOrNull(map['invoice_title']),
        receivedBy: asStringOrNull(map['received_by_name']),
      );
}

@immutable
class FeeDiscount {
  const FeeDiscount({
    required this.id,
    required this.studentId,
    required this.discountType,
    required this.value,
    this.categoryId,
    this.sessionId,
    this.reason,
    this.isActive = true,
    this.studentName,
    this.categoryName,
  });

  final int id;
  final int studentId;
  final String discountType;
  final double value;
  final int? categoryId;
  final int? sessionId;
  final String? reason;
  final bool isActive;
  final String? studentName;
  final String? categoryName;

  /// Applies this discount to an invoice amount.
  double applyTo(double amount) {
    final raw = discountType == 'percent' ? amount * value / 100 : value;
    return roundMoney(raw.clamp(0, amount));
  }

  factory FeeDiscount.fromMap(Map<String, Object?> map) => FeeDiscount(
        id: asInt(map['id']),
        studentId: asInt(map['student_id']),
        discountType: asString(map['discount_type'], 'percent'),
        value: asDouble(map['value']),
        categoryId: asIntOrNull(map['fee_category_id']),
        sessionId: asIntOrNull(map['session_id']),
        reason: asStringOrNull(map['reason']),
        isActive: asBool(map['is_active'], fallback: true),
        studentName: asStringOrNull(map['student_name']),
        categoryName: asStringOrNull(map['category_name']),
      );
}

@immutable
class ExpenseCategory {
  const ExpenseCategory({required this.id, required this.name, this.description});

  final int id;
  final String name;
  final String? description;

  factory ExpenseCategory.fromMap(Map<String, Object?> map) => ExpenseCategory(
        id: asInt(map['id']),
        name: asString(map['name']),
        description: asStringOrNull(map['description']),
      );
}

@immutable
class Expense {
  const Expense({
    required this.id,
    required this.title,
    required this.amount,
    required this.expenseDate,
    required this.paymentMethod,
    this.categoryId,
    this.categoryName,
    this.description,
    this.attachmentPath,
    this.recordedBy,
  });

  final int id;
  final String title;
  final double amount;
  final DateTime expenseDate;
  final String paymentMethod;
  final int? categoryId;
  final String? categoryName;
  final String? description;
  final String? attachmentPath;
  final String? recordedBy;

  factory Expense.fromMap(Map<String, Object?> map) => Expense(
        id: asInt(map['id']),
        title: asString(map['title']),
        amount: asDouble(map['amount']),
        expenseDate: asDate(map['expense_date']) ?? DateTime.now(),
        paymentMethod: asString(map['payment_method'], 'cash'),
        categoryId: asIntOrNull(map['expense_category_id']),
        categoryName: asStringOrNull(map['category_name']),
        description: asStringOrNull(map['description']),
        attachmentPath: asStringOrNull(map['attachment_path']),
        recordedBy: asStringOrNull(map['recorded_by_name']),
      );
}

@immutable
class SalaryStructure {
  const SalaryStructure({
    required this.employeeId,
    required this.basic,
    this.houseAllowance = 0,
    this.transportAllowance = 0,
    this.medicalAllowance = 0,
    this.otherAllowance = 0,
    this.taxDeduction = 0,
    this.providentFund = 0,
    this.otherDeduction = 0,
    this.employeeName,
    this.designation,
  });

  final int employeeId;
  final double basic;
  final double houseAllowance;
  final double transportAllowance;
  final double medicalAllowance;
  final double otherAllowance;
  final double taxDeduction;
  final double providentFund;
  final double otherDeduction;
  final String? employeeName;
  final String? designation;

  double get totalAllowances =>
      roundMoney(houseAllowance + transportAllowance + medicalAllowance + otherAllowance);

  double get totalDeductions => roundMoney(taxDeduction + providentFund + otherDeduction);

  double get gross => roundMoney(basic + totalAllowances);

  double get net => roundMoney(gross - totalDeductions);

  factory SalaryStructure.fromMap(Map<String, Object?> map) => SalaryStructure(
        employeeId: asInt(map['employee_id']),
        basic: asDouble(map['basic']),
        houseAllowance: asDouble(map['house_allowance']),
        transportAllowance: asDouble(map['transport_allowance']),
        medicalAllowance: asDouble(map['medical_allowance']),
        otherAllowance: asDouble(map['other_allowance']),
        taxDeduction: asDouble(map['tax_deduction']),
        providentFund: asDouble(map['provident_fund']),
        otherDeduction: asDouble(map['other_deduction']),
        employeeName: asStringOrNull(map['employee_name']),
        designation: asStringOrNull(map['designation']),
      );
}

@immutable
class PayrollRun {
  const PayrollRun({
    required this.id,
    required this.period,
    required this.status,
    required this.createdAt,
    this.itemCount = 0,
    this.totalNet = 0,
  });

  final int id;
  final String period;
  final String status;
  final DateTime createdAt;
  final int itemCount;
  final double totalNet;

  factory PayrollRun.fromMap(Map<String, Object?> map) => PayrollRun(
        id: asInt(map['id']),
        period: asString(map['period']),
        status: asString(map['status'], 'draft'),
        createdAt: asDateTime(map['created_at']) ?? DateTime.now(),
        itemCount: asInt(map['item_count']),
        totalNet: asDouble(map['total_net']),
      );
}

@immutable
class PayrollItem {
  const PayrollItem({
    required this.id,
    required this.runId,
    required this.employeeId,
    required this.basic,
    required this.allowances,
    required this.deductions,
    required this.bonus,
    required this.netPay,
    required this.status,
    this.employeeName,
    this.designation,
    this.paidOn,
    this.period,
  });

  final int id;
  final int runId;
  final int employeeId;
  final double basic;
  final double allowances;
  final double deductions;
  final double bonus;
  final double netPay;
  final String status;
  final String? employeeName;
  final String? designation;
  final DateTime? paidOn;
  final String? period;

  double get gross => roundMoney(basic + allowances + bonus);

  factory PayrollItem.fromMap(Map<String, Object?> map) => PayrollItem(
        id: asInt(map['id']),
        runId: asInt(map['run_id']),
        employeeId: asInt(map['employee_id']),
        basic: asDouble(map['basic']),
        allowances: asDouble(map['allowances']),
        deductions: asDouble(map['deductions']),
        bonus: asDouble(map['bonus']),
        netPay: asDouble(map['net_pay']),
        status: asString(map['status'], 'pending'),
        employeeName: asStringOrNull(map['employee_name']),
        designation: asStringOrNull(map['designation']),
        paidOn: asDate(map['paid_on']),
        period: asStringOrNull(map['period']),
      );
}

/// Aggregated finance figures used by dashboards and reports.
@immutable
class FinanceSummary {
  const FinanceSummary({
    required this.collected,
    required this.outstanding,
    required this.invoiced,
    this.discount = 0,
  });

  final double collected;
  final double outstanding;
  final double invoiced;
  final double discount;

  factory FinanceSummary.fromMap(Map<String, Object?> map) => FinanceSummary(
        collected: asDouble(map['collected']),
        outstanding: asDouble(map['outstanding']),
        invoiced: asDouble(map['invoiced']),
        discount: asDouble(map['discount']),
      );
}
