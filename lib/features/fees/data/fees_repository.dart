import 'package:sqflite_common/sqlite_api.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/security/permissions.dart';
import '../../../core/services/audit_service.dart';
import '../../../core/services/sequence_service.dart';
import '../../../core/utils/app_exceptions.dart';
import '../../../core/utils/folders.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/finance.dart';
import '../../../shared/models/map_utils.dart';
import '../domain/fee_calculator.dart';

class InvoiceGenerationOutcome {
  const InvoiceGenerationOutcome({required this.created, required this.skipped});

  final int created;
  final int skipped;
}

class FeesRepository {
  FeesRepository(this._db, this._audit);

  final AppDatabase _db;
  final AuditService _audit;

  Future<List<FeeCategory>> categories({bool onlyActive = false}) async {
    final rows = await _db.db.query('fee_categories', where: onlyActive ? 'is_active = 1' : null, orderBy: 'name');
    return rows.map(FeeCategory.fromMap).toList(growable: false);
  }

  Future<int> saveCategory(
    AuthContext actor, {
    int? id,
    required String name,
    String? description,
    String frequency = 'monthly',
    bool isActive = true,
  }) async {
    actor.require(Perm.feesManage);
    if (name.trim().isEmpty) throw const ValidationException(ValidationMsgs.required);
    return _db.transaction((txn) async {
      final values = <String, Object?>{
        'name': name.trim(),
        'description': description,
        'frequency': frequency,
        'is_active': isActive ? 1 : 0,
      };
      if (id == null) {
        final newId = await txn.insert('fee_categories', <String, Object?>{...values, 'created_at': nowStamp()});
        await _audit.log(txn, actor: actor, action: 'fee_category_created', entity: 'fee_category', entityId: newId);
        return newId;
      }
      await txn.update('fee_categories', values, where: 'id = ?', whereArgs: <Object?>[id]);
      await _audit.log(txn, actor: actor, action: 'fee_category_updated', entity: 'fee_category', entityId: id);
      return id;
    });
  }

  Future<List<FeeStructure>> structures(int sessionId) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT f.*, c.name AS class_name, fc.name AS category_name, fc.frequency
      FROM fee_structures f
      JOIN classes c ON c.id = f.class_id
      JOIN fee_categories fc ON fc.id = f.fee_category_id
      WHERE f.session_id = ? ORDER BY c.level_order, fc.name
      ''',
      <Object?>[sessionId],
    );
    return rows.map(FeeStructure.fromMap).toList(growable: false);
  }

  Future<int> saveStructure(
    AuthContext actor, {
    required int sessionId,
    required int classId,
    required int categoryId,
    required double amount,
    int dueDay = 10,
  }) async {
    actor.require(Perm.feesManage);
    if (amount < 0) throw const ValidationException(ValidationMsgs.negative);
    try {
      return await _db.transaction((txn) async {
        final id = await txn.insert(
          'fee_structures',
          <String, Object?>{
            'session_id': sessionId,
            'class_id': classId,
            'fee_category_id': categoryId,
            'amount': roundMoney(amount),
            'due_day': dueDay.clamp(1, 28),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        await _audit.log(txn, actor: actor, action: 'fee_structure_saved', entity: 'fee_structure', entityId: id);
        return id;
      });
    } on DatabaseException catch (error) {
      if ('$error'.contains('UNIQUE')) throw const ConflictException('validation.duplicate');
      rethrow;
    }
  }

  (String, List<Object?>) _invoicesWhere({
    int? sessionId,
    String? status,
    int? studentId,
    String? search,
    DateTime? from,
    DateTime? to,
  }) {
    final clauses = <String>[];
    final args = <Object?>[];
    if (sessionId != null) {
      clauses.add('i.session_id = ?');
      args.add(sessionId);
    }
    if (status != null && status.isNotEmpty && status != 'all') {
      clauses.add('i.status = ?');
      args.add(status);
    }
    if (studentId != null) {
      clauses.add('i.student_id = ?');
      args.add(studentId);
    }
    if (search != null && search.trim().isNotEmpty) {
      clauses.add('(s.full_name LIKE ? OR i.invoice_no LIKE ? OR s.student_uid LIKE ?)');
      final like = '%${search.trim()}%';
      args.addAll(<Object?>[like, like, like]);
    }
    if (from != null) {
      clauses.add('i.due_date >= ?');
      args.add(Formatters.isoDate(from));
    }
    if (to != null) {
      clauses.add('i.due_date <= ?');
      args.add(Formatters.isoDate(to));
    }
    return (clauses.isEmpty ? '' : 'WHERE ${clauses.join(' AND ')}', args);
  }

  /// How many invoices [invoices] would give without its limit.
  Future<int> countInvoices({String? status, String? search}) {
    final (where, args) = _invoicesWhere(status: status, search: search);
    return _db.count('SELECT COUNT(*) FROM fee_invoices i JOIN students s ON s.id = i.student_id $where', args);
  }

  Future<List<FeeInvoice>> invoices({
    int? sessionId,
    String? status,
    int? studentId,
    String? search,
    DateTime? from,
    DateTime? to,
    int limit = -1,
  }) async {
    final (where, args) =
        _invoicesWhere(sessionId: sessionId, status: status, studentId: studentId, search: search, from: from, to: to);
    final rows = await _db.db.rawQuery(
      '''
      SELECT i.*, s.full_name AS student_name, s.student_uid, c.name AS class_name, sec.name AS section_name,
             fc.name AS category_name
      FROM fee_invoices i
      JOIN students s ON s.id = i.student_id
      LEFT JOIN classes c ON c.id = s.current_class_id
      LEFT JOIN sections sec ON sec.id = s.current_section_id
      LEFT JOIN fee_categories fc ON fc.id = i.fee_category_id
      $where
      ORDER BY i.due_date DESC, i.id DESC LIMIT ?
      ''',
      <Object?>[...args, limit],
    );
    return rows.map(FeeInvoice.fromMap).toList(growable: false);
  }

  Future<FeeInvoice?> invoiceById(int id) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT i.*, s.full_name AS student_name, s.student_uid, c.name AS class_name, sec.name AS section_name,
             fc.name AS category_name
      FROM fee_invoices i
      JOIN students s ON s.id = i.student_id
      LEFT JOIN classes c ON c.id = s.current_class_id
      LEFT JOIN sections sec ON sec.id = s.current_section_id
      LEFT JOIN fee_categories fc ON fc.id = i.fee_category_id
      WHERE i.id = ?
      ''',
      <Object?>[id],
    );
    return rows.isEmpty ? null : FeeInvoice.fromMap(rows.first);
  }

  Future<int> createInvoice(
    AuthContext actor, {
    required int studentId,
    required int sessionId,
    int? categoryId,
    required String title,
    required double amount,
    double discount = 0,
    double fine = 0,
    required DateTime dueDate,
    String? periodLabel,
    String? note,
  }) async {
    actor.require(Perm.feesManage);
    if (title.trim().isEmpty) throw const ValidationException(ValidationMsgs.required);
    if (amount <= 0) throw const ValidationException(ValidationMsgs.range);
    return _db.transaction((txn) async {
      final invoiceNo = await SequenceService.next(txn, key: 'invoice', prefix: 'INV', width: 6);
      final payable = FeeCalculator.payable(amount: amount, discount: discount, fine: fine);
      final id = await txn.insert('fee_invoices', <String, Object?>{
        'invoice_no': invoiceNo,
        'student_id': studentId,
        'session_id': sessionId,
        'fee_category_id': categoryId,
        'title': title.trim(),
        'period_label': periodLabel,
        'amount': roundMoney(amount),
        'discount': roundMoney(discount),
        'fine': roundMoney(fine),
        'paid_amount': 0,
        'due_date': Formatters.isoDate(dueDate),
        'status': payable <= 0 ? StatusCodes.paid : StatusCodes.due,
        'note': note,
        'created_by': actor.userIdOrNull,
        'created_at': nowStamp(),
        'updated_at': nowStamp(),
      });
      await _audit.log(txn, actor: actor, action: 'invoice_created', entity: 'fee_invoice', entityId: id, details: invoiceNo);
      return id;
    });
  }

  /// Bulk invoice generation from the class fee structure, skipping duplicates
  /// (same student, category and period).
  Future<InvoiceGenerationOutcome> generateInvoices(
    AuthContext actor, {
    required int sessionId,
    required int classId,
    required int categoryId,
    required String periodLabel,
    required DateTime dueDate,
    int? sectionId,
  }) async {
    actor.require(Perm.feesManage);
    return _db.transaction((txn) async {
      final structureRows = await txn.query(
        'fee_structures',
        where: 'session_id = ? AND class_id = ? AND fee_category_id = ?',
        whereArgs: <Object?>[sessionId, classId, categoryId],
      );
      if (structureRows.isEmpty) throw const ValidationException('fees.applyStructure');
      final structure = FeeStructure.fromMap(structureRows.first);
      final categoryRows = await txn.query('fee_categories', where: 'id = ?', whereArgs: <Object?>[categoryId]);
      final category = FeeCategory.fromMap(categoryRows.first);

      final students = await txn.rawQuery(
        '''
        SELECT s.id FROM students s
        JOIN enrollments e ON e.student_id = s.id AND e.session_id = ?
        WHERE e.class_id = ? ${sectionId == null ? '' : 'AND e.section_id = ?'} AND s.status != 'archived'
        ''',
        <Object?>[sessionId, classId, if (sectionId != null) sectionId],
      );

      var created = 0;
      var skipped = 0;
      for (final row in students) {
        final studentId = asInt(row['id']);
        final existing = await txn.query(
          'fee_invoices',
          columns: <String>['id'],
          where: 'student_id = ? AND fee_category_id = ? AND period_label IS ?',
          whereArgs: <Object?>[studentId, categoryId, periodLabel],
        );
        if (existing.isNotEmpty) {
          skipped++;
          continue;
        }
        final discountRows = await txn.query(
          'fee_discounts',
          where: "student_id = ? AND is_active = 1 AND (fee_category_id IS NULL OR fee_category_id = ?) AND (session_id IS NULL OR session_id = ?)",
          whereArgs: <Object?>[studentId, categoryId, sessionId],
        );
        final discounts = discountRows.map(FeeDiscount.fromMap);
        final discount = FeeCalculator.totalDiscount(structure.amount, discounts);
        final invoiceNo = await SequenceService.next(txn, key: 'invoice', prefix: 'INV', width: 6);
        await txn.insert('fee_invoices', <String, Object?>{
          'invoice_no': invoiceNo,
          'student_id': studentId,
          'session_id': sessionId,
          'fee_category_id': categoryId,
          'fee_structure_id': structure.id,
          'title': '${category.name} — $periodLabel',
          'period_label': periodLabel,
          'amount': roundMoney(structure.amount),
          'discount': discount,
          'fine': 0,
          'paid_amount': 0,
          'due_date': Formatters.isoDate(dueDate),
          'status': StatusCodes.due,
          'created_by': actor.userIdOrNull,
          'created_at': nowStamp(),
          'updated_at': nowStamp(),
        });
        created++;
      }
      await _audit.log(
        txn,
        actor: actor,
        action: 'invoices_generated',
        entity: 'fee_invoice',
        details: '$created created, $skipped skipped ($periodLabel)',
      );
      return InvoiceGenerationOutcome(created: created, skipped: skipped);
    });
  }

  /// Records a payment exactly once per [clientToken] and recomputes the
  /// invoice balance from the payment rows inside the same transaction.
  Future<FeePayment> collectPayment(
    AuthContext actor, {
    required int invoiceId,
    required double amount,
    required String method,
    required DateTime paidOn,
    required String clientToken,
    String? reference,
    String? note,
  }) async {
    actor.require(Perm.feesCollect);
    if (amount <= 0) throw const ValidationException(ValidationMsgs.range);
    return _db.transaction((txn) async {
      final duplicate = await txn.query('fee_payments', columns: <String>['id'], where: 'client_token = ?', whereArgs: <Object?>[clientToken]);
      if (duplicate.isNotEmpty) throw const ConflictException('fees.duplicatePayment');

      final invoiceRows = await txn.query('fee_invoices', where: 'id = ?', whereArgs: <Object?>[invoiceId]);
      if (invoiceRows.isEmpty) throw const NotFoundException();
      final invoice = FeeInvoice.fromMap(invoiceRows.first);
      if (invoice.status == StatusCodes.cancelled) throw const ConflictException('fees.overpay');

      final paidRows = await txn.rawQuery(
        'SELECT COALESCE(SUM(amount), 0) AS paid FROM fee_payments WHERE invoice_id = ? AND is_reversed = 0',
        <Object?>[invoiceId],
      );
      final alreadyPaid = asDouble(paidRows.first['paid']);
      if (FeeCalculator.isOverpayment(payable: invoice.payable, alreadyPaid: alreadyPaid, incoming: amount)) {
        throw const ValidationException('fees.overpay');
      }

      final receiptNo = await SequenceService.next(txn, key: 'receipt', prefix: 'RCP', width: 6);
      final paymentId = await txn.insert('fee_payments', <String, Object?>{
        'receipt_no': receiptNo,
        'invoice_id': invoiceId,
        'student_id': invoice.studentId,
        'amount': roundMoney(amount),
        'method': method,
        'paid_on': Formatters.isoDate(paidOn),
        'reference': reference,
        'note': note,
        'received_by': actor.userIdOrNull,
        'is_reversed': 0,
        'client_token': clientToken,
        'created_at': nowStamp(),
      });

      final newPaid = roundMoney(alreadyPaid + amount);
      await txn.update(
        'fee_invoices',
        <String, Object?>{
          'paid_amount': newPaid,
          'status': FeeCalculator.statusFor(payable: invoice.payable, paid: newPaid),
          'updated_at': nowStamp(),
        },
        where: 'id = ?',
        whereArgs: <Object?>[invoiceId],
      );
      await _audit.log(txn, actor: actor, action: 'payment_received', entity: 'fee_payment', entityId: paymentId, details: receiptNo);

      final rows = await txn.rawQuery(
        '''
        SELECT p.*, s.full_name AS student_name, i.invoice_no, i.title AS invoice_title, u.full_name AS received_by_name
        FROM fee_payments p
        JOIN students s ON s.id = p.student_id
        JOIN fee_invoices i ON i.id = p.invoice_id
        LEFT JOIN users u ON u.id = p.received_by
        WHERE p.id = ?
        ''',
        <Object?>[paymentId],
      );
      return FeePayment.fromMap(rows.first);
    });
  }

  Future<void> reversePayment(AuthContext actor, int paymentId, {String? reason}) async {
    actor.require(Perm.feesManage);
    await _db.transaction((txn) async {
      final rows = await txn.query('fee_payments', where: 'id = ?', whereArgs: <Object?>[paymentId]);
      if (rows.isEmpty) throw const NotFoundException();
      final payment = rows.first;
      if (asBool(payment['is_reversed'])) throw const ConflictException('fees.duplicatePayment');
      await txn.update(
        'fee_payments',
        <String, Object?>{'is_reversed': 1, 'note': reason ?? asStringOrNull(payment['note'])},
        where: 'id = ?',
        whereArgs: <Object?>[paymentId],
      );
      final invoiceId = asInt(payment['invoice_id']);
      final paidRows = await txn.rawQuery(
        'SELECT COALESCE(SUM(amount), 0) AS paid FROM fee_payments WHERE invoice_id = ? AND is_reversed = 0',
        <Object?>[invoiceId],
      );
      final paid = asDouble(paidRows.first['paid']);
      final invoiceRows = await txn.query('fee_invoices', where: 'id = ?', whereArgs: <Object?>[invoiceId]);
      final invoice = FeeInvoice.fromMap(invoiceRows.first);
      await txn.update(
        'fee_invoices',
        <String, Object?>{
          'paid_amount': paid,
          'status': FeeCalculator.statusFor(payable: invoice.payable, paid: paid),
          'updated_at': nowStamp(),
        },
        where: 'id = ?',
        whereArgs: <Object?>[invoiceId],
      );
      await _audit.log(txn, actor: actor, action: 'payment_reversed', entity: 'fee_payment', entityId: paymentId, details: reason);
    });
  }

  Future<List<FeePayment>> payments({
    int? invoiceId,
    int? studentId,
    DateTime? from,
    DateTime? to,
    int limit = -1,
  }) async {
    final clauses = <String>['p.is_reversed = 0'];
    final args = <Object?>[];
    if (invoiceId != null) {
      clauses.add('p.invoice_id = ?');
      args.add(invoiceId);
    }
    if (studentId != null) {
      clauses.add('p.student_id = ?');
      args.add(studentId);
    }
    if (from != null) {
      clauses.add('p.paid_on >= ?');
      args.add(Formatters.isoDate(from));
    }
    if (to != null) {
      clauses.add('p.paid_on <= ?');
      args.add(Formatters.isoDate(to));
    }
    args.add(limit);
    final rows = await _db.db.rawQuery(
      '''
      SELECT p.*, s.full_name AS student_name, i.invoice_no, i.title AS invoice_title, u.full_name AS received_by_name
      FROM fee_payments p
      JOIN students s ON s.id = p.student_id
      JOIN fee_invoices i ON i.id = p.invoice_id
      LEFT JOIN users u ON u.id = p.received_by
      WHERE ${clauses.join(' AND ')}
      ORDER BY p.paid_on DESC, p.id DESC LIMIT ?
      ''',
      args,
    );
    return rows.map(FeePayment.fromMap).toList(growable: false);
  }

  Future<List<FeeDiscount>> discounts({int? studentId}) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT d.*, s.full_name AS student_name, fc.name AS category_name
      FROM fee_discounts d
      JOIN students s ON s.id = d.student_id
      LEFT JOIN fee_categories fc ON fc.id = d.fee_category_id
      ${studentId == null ? '' : 'WHERE d.student_id = ?'}
      ORDER BY d.created_at DESC
      ''',
      studentId == null ? null : <Object?>[studentId],
    );
    return rows.map(FeeDiscount.fromMap).toList(growable: false);
  }

  Future<int> saveDiscount(
    AuthContext actor, {
    required int studentId,
    int? categoryId,
    int? sessionId,
    required String discountType,
    required double value,
    String? reason,
    bool isActive = true,
  }) async {
    actor.require(Perm.feesManage);
    if (value < 0) throw const ValidationException(ValidationMsgs.negative);
    if (discountType == StatusCodes.percent && value > 100) {
      throw const ValidationException(ValidationMsgs.range);
    }
    return _db.transaction((txn) async {
      final id = await txn.insert('fee_discounts', <String, Object?>{
        'student_id': studentId,
        'fee_category_id': categoryId,
        'session_id': sessionId,
        'discount_type': discountType,
        'value': value,
        'reason': reason,
        'is_active': isActive ? 1 : 0,
        'created_at': nowStamp(),
      });
      await _audit.log(txn, actor: actor, action: 'discount_saved', entity: 'fee_discount', entityId: id);
      return id;
    });
  }

  Future<FinanceSummary> summary({required DateTime from, required DateTime to, int? sessionId}) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT
        COALESCE(SUM(p.amount), 0) AS collected
      FROM fee_payments p
      WHERE p.is_reversed = 0 AND p.paid_on BETWEEN ? AND ?
      ''',
      <Object?>[Formatters.isoDate(from), Formatters.isoDate(to)],
    );
    final invoiceRows = await _db.db.rawQuery(
      '''
      SELECT
        COALESCE(SUM(amount - discount + fine), 0) AS invoiced,
        COALESCE(SUM(paid_amount), 0) AS paid,
        COALESCE(SUM(discount), 0) AS discount
      FROM fee_invoices
      WHERE status != 'cancelled' ${sessionId == null ? '' : 'AND session_id = ?'}
      ''',
      sessionId == null ? null : <Object?>[sessionId],
    );
    final invoiced = asDouble(invoiceRows.first['invoiced']);
    final paid = asDouble(invoiceRows.first['paid']);
    return FinanceSummary(
      collected: roundMoney(asDouble(rows.first['collected'])),
      outstanding: roundMoney(invoiced - paid),
      invoiced: roundMoney(invoiced),
      discount: roundMoney(asDouble(invoiceRows.first['discount'])),
    );
  }

  Future<List<Map<String, Object?>>> outstandingRows({int? sessionId, int? classId}) async {
    final clauses = <String>["i.status IN ('due','partial')"];
    final args = <Object?>[];
    if (sessionId != null) {
      clauses.add('i.session_id = ?');
      args.add(sessionId);
    }
    if (classId != null) {
      clauses.add('s.current_class_id = ?');
      args.add(classId);
    }
    return _db.db.rawQuery(
      '''
      SELECT s.student_uid, s.full_name AS student_name, c.name AS class_name, sec.name AS section_name,
             COUNT(i.id) AS invoices, SUM(i.amount - i.discount + i.fine - i.paid_amount) AS balance
      FROM fee_invoices i
      JOIN students s ON s.id = i.student_id
      LEFT JOIN classes c ON c.id = s.current_class_id
      LEFT JOIN sections sec ON sec.id = s.current_section_id
      WHERE ${clauses.join(' AND ')}
      GROUP BY s.id ORDER BY balance DESC
      ''',
      args.isEmpty ? null : args,
    );
  }

  Future<List<Map<String, Object?>>> paymentsForReport({
    required DateTime from,
    required DateTime to,
  }) async {
    return _db.db.rawQuery(
      '''
      SELECT p.receipt_no, p.paid_on, s.full_name AS student_name, s.student_uid, i.invoice_no,
             p.amount, p.method, p.reference
      FROM fee_payments p
      JOIN students s ON s.id = p.student_id
      JOIN fee_invoices i ON i.id = p.invoice_id
      WHERE p.is_reversed = 0 AND p.paid_on BETWEEN ? AND ?
      ORDER BY p.paid_on DESC
      ''',
      <Object?>[Formatters.isoDate(from), Formatters.isoDate(to)],
    );
  }
}
