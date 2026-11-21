import 'package:sqflite_common/sqlite_api.dart';

import '../../../core/database/app_database.dart';
import '../../../core/security/permissions.dart';
import '../../../core/services/audit_service.dart';
import '../../../core/utils/app_exceptions.dart';
import '../../../core/utils/folders.dart';
import '../../../shared/models/finance.dart';
import '../../../shared/models/map_utils.dart';
import '../domain/payroll_calculator.dart';

class PayrollRepository {
  PayrollRepository(this._db, this._audit);

  final AppDatabase _db;
  final AuditService _audit;

  Future<List<PayrollRun>> runs() async {
    final rows = await _db.db.rawQuery('''
      SELECT r.*, (SELECT COUNT(*) FROM payroll_items i WHERE i.run_id = r.id) AS item_count,
             (SELECT COALESCE(SUM(net_pay), 0) FROM payroll_items i WHERE i.run_id = r.id) AS total_net
      FROM payroll_runs r ORDER BY r.period DESC
    ''');
    return rows.map(PayrollRun.fromMap).toList(growable: false);
  }

  Future<List<PayrollItem>> items(int runId) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT i.*, e.full_name AS employee_name, e.designation, r.period
      FROM payroll_items i
      JOIN employees e ON e.id = i.employee_id
      JOIN payroll_runs r ON r.id = i.run_id
      WHERE i.run_id = ? ORDER BY e.full_name
      ''',
      <Object?>[runId],
    );
    return rows.map(PayrollItem.fromMap).toList(growable: false);
  }

  /// Creates a payroll run for `period` (YYYY-MM) and generates one item per
  /// active employee that has a salary structure.
  Future<int> generate(AuthContext actor, {required String period, String? note}) async {
    actor.require(Perm.payrollManage);
    if (!RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(period)) {
      throw const ValidationException(ValidationMsgs.range, detail: 'period must be YYYY-MM');
    }
    try {
      return await _db.transaction((txn) async {
        final duplicate = await txn.query('payroll_runs', columns: <String>['id'], where: 'period = ?', whereArgs: <Object?>[period]);
        if (duplicate.isNotEmpty) throw const ConflictException('payroll.runExists');
        final runId = await txn.insert('payroll_runs', <String, Object?>{
          'period': period,
          'status': 'draft',
          'note': note,
          'created_by': actor.userIdOrNull,
          'created_at': nowStamp(),
        });
        final rows = await txn.rawQuery(
          '''
          SELECT s.*, e.id AS emp_id FROM salary_structures s
          JOIN employees e ON e.id = s.employee_id
          WHERE e.employment_status = 'active'
          ''',
        );
        for (final row in rows) {
          final structure = SalaryStructure.fromMap(<String, Object?>{...row, 'employee_id': row['emp_id']});
          await txn.insert('payroll_items', <String, Object?>{
            'run_id': runId,
            'employee_id': structure.employeeId,
            'basic': structure.basic,
            'allowances': PayrollCalculator.allowances(structure),
            'deductions': PayrollCalculator.deductions(structure),
            'bonus': 0,
            'net_pay': PayrollCalculator.net(structure),
            'status': 'pending',
          });
        }
        await _audit.log(txn, actor: actor, action: 'payroll_generated', entity: 'payroll_run', entityId: runId, details: period);
        return runId;
      });
    } on DatabaseException catch (error) {
      if ('$error'.contains('UNIQUE')) throw const ConflictException('payroll.runExists');
      rethrow;
    }
  }

  Future<void> updateItemBonus(AuthContext actor, int itemId, {double? bonus}) async {
    actor.require(Perm.payrollManage);
    if (bonus != null && bonus < 0) throw const ValidationException(ValidationMsgs.negative);
    await _db.transaction((txn) async {
      final rows = await txn.query('payroll_items', where: 'id = ?', whereArgs: <Object?>[itemId]);
      if (rows.isEmpty) throw const NotFoundException();
      final item = PayrollItem.fromMap(rows.first);
      final newBonus = bonus ?? item.bonus;
      await txn.update(
        'payroll_items',
        <String, Object?>{
          'bonus': newBonus,
          'net_pay': PayrollCalculator.netFromComponents(
            basic: item.basic,
            allowances: item.allowances,
            deductions: item.deductions,
            bonus: newBonus,
          ),
        },
        where: 'id = ?',
        whereArgs: <Object?>[itemId],
      );
      await _audit.log(txn, actor: actor, action: 'payroll_bonus', entity: 'payroll_item', entityId: itemId, details: '$newBonus');
    });
  }

  Future<void> markRunPaid(AuthContext actor, int runId) async {
    actor.require(Perm.payrollManage);
    await _db.transaction((txn) async {
      await txn.update(
        'payroll_items',
        <String, Object?>{'status': 'paid', 'paid_on': nowDate()},
        where: 'run_id = ?',
        whereArgs: <Object?>[runId],
      );
      await txn.update(
        'payroll_runs',
        <String, Object?>{'status': 'paid'},
        where: 'id = ?',
        whereArgs: <Object?>[runId],
      );
      await _audit.log(txn, actor: actor, action: 'payroll_paid', entity: 'payroll_run', entityId: runId);
    });
  }

  Future<PayrollItem?> item(int itemId) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT i.*, e.full_name AS employee_name, e.designation, r.period
      FROM payroll_items i JOIN employees e ON e.id = i.employee_id
      JOIN payroll_runs r ON r.id = i.run_id WHERE i.id = ?
      ''',
      <Object?>[itemId],
    );
    return rows.isEmpty ? null : PayrollItem.fromMap(rows.first);
  }

  Future<Map<String, double>> totals(int runId) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT COALESCE(SUM(basic),0) AS basic, COALESCE(SUM(allowances),0) AS allowances,
             COALESCE(SUM(deductions),0) AS deductions, COALESCE(SUM(bonus),0) AS bonus,
             COALESCE(SUM(net_pay),0) AS net
      FROM payroll_items WHERE run_id = ?
      ''',
      <Object?>[runId],
    );
    final row = rows.first;
    return <String, double>{
      'basic': asDouble(row['basic']),
      'allowances': asDouble(row['allowances']),
      'deductions': asDouble(row['deductions']),
      'bonus': asDouble(row['bonus']),
      'net': asDouble(row['net']),
    };
  }

  Future<List<Map<String, Object?>>> reportRows({required String period}) async {
    return _db.db.rawQuery(
      '''
      SELECT e.employee_code, e.full_name, e.designation, i.basic, i.allowances, i.deductions, i.bonus,
             i.net_pay, i.status
      FROM payroll_items i
      JOIN payroll_runs r ON r.id = i.run_id
      JOIN employees e ON e.id = i.employee_id
      WHERE r.period = ? ORDER BY e.full_name
      ''',
      <Object?>[period],
    );
  }
}
