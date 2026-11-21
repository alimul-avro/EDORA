
import '../../../core/database/app_database.dart';
import '../../../core/security/permissions.dart';
import '../../../core/services/audit_service.dart';
import '../../../core/utils/app_exceptions.dart';
import '../../../core/utils/folders.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/finance.dart';
import '../../../shared/models/map_utils.dart';

class ExpensesRepository {
  ExpensesRepository(this._db, this._audit);

  final AppDatabase _db;
  final AuditService _audit;

  Future<List<ExpenseCategory>> categories() async {
    final rows = await _db.db.query('expense_categories', orderBy: 'name');
    return rows.map(ExpenseCategory.fromMap).toList(growable: false);
  }

  Future<int> saveCategory(AuthContext actor, {int? id, required String name, String? description}) async {
    actor.require(Perm.expensesManage);
    if (name.trim().isEmpty) throw const ValidationException(ValidationMsgs.required);
    if (id == null) {
      return _db.transaction((txn) async {
        final newId = await txn.insert('expense_categories', <String, Object?>{
          'name': name.trim(),
          'description': description,
          'created_at': nowStamp(),
        });
        await _audit.log(txn, actor: actor, action: 'expense_category_created', entity: 'expense_category', entityId: newId);
        return newId;
      });
    }
    await _db.db.update(
      'expense_categories',
      <String, Object?>{'name': name.trim(), 'description': description},
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    return id;
  }

  Future<List<Expense>> list({
    String? search,
    int? categoryId,
    DateTime? from,
    DateTime? to,
    int limit = 500,
  }) async {
    final clauses = <String>[];
    final args = <Object?>[];
    if (search != null && search.trim().isNotEmpty) {
      clauses.add('(e.title LIKE ? OR e.description LIKE ?)');
      final like = '%${search.trim()}%';
      args.addAll(<Object?>[like, like]);
    }
    if (categoryId != null) {
      clauses.add('e.expense_category_id = ?');
      args.add(categoryId);
    }
    if (from != null) {
      clauses.add('e.expense_date >= ?');
      args.add(Formatters.isoDate(from));
    }
    if (to != null) {
      clauses.add('e.expense_date <= ?');
      args.add(Formatters.isoDate(to));
    }
    args.add(limit);
    final rows = await _db.db.rawQuery(
      '''
      SELECT e.*, c.name AS category_name, u.full_name AS recorded_by_name
      FROM expenses e
      LEFT JOIN expense_categories c ON c.id = e.expense_category_id
      LEFT JOIN users u ON u.id = e.recorded_by
      ${clauses.isEmpty ? '' : 'WHERE ${clauses.join(' AND ')}'}
      ORDER BY e.expense_date DESC, e.id DESC LIMIT ?
      ''',
      args,
    );
    return rows.map(Expense.fromMap).toList(growable: false);
  }

  Future<int> create(
    AuthContext actor, {
    required String title,
    required double amount,
    required DateTime expenseDate,
    required String paymentMethod,
    int? categoryId,
    String? description,
    String? attachmentPath,
  }) async {
    actor.require(Perm.expensesManage);
    if (title.trim().isEmpty) throw const ValidationException(ValidationMsgs.required);
    if (amount <= 0) throw const ValidationException(ValidationMsgs.range);
    return _db.transaction((txn) async {
      final id = await txn.insert('expenses', <String, Object?>{
        'expense_category_id': categoryId,
        'title': title.trim(),
        'amount': roundMoney(amount),
        'expense_date': Formatters.isoDate(expenseDate),
        'payment_method': paymentMethod,
        'description': description,
        'attachment_path': attachmentPath,
        'recorded_by': actor.userIdOrNull,
        'created_at': nowStamp(),
      });
      await _audit.log(txn, actor: actor, action: 'expense_created', entity: 'expense', entityId: id, details: title);
      return id;
    });
  }

  Future<void> update(
    AuthContext actor,
    int id, {
    required String title,
    required double amount,
    required DateTime expenseDate,
    required String paymentMethod,
    int? categoryId,
    String? description,
    String? attachmentPath,
  }) async {
    actor.require(Perm.expensesManage);
    await _db.transaction((txn) async {
      await txn.update(
        'expenses',
        <String, Object?>{
          'expense_category_id': categoryId,
          'title': title.trim(),
          'amount': roundMoney(amount),
          'expense_date': Formatters.isoDate(expenseDate),
          'payment_method': paymentMethod,
          'description': description,
          'attachment_path': attachmentPath,
        },
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
      await _audit.log(txn, actor: actor, action: 'expense_updated', entity: 'expense', entityId: id);
    });
  }

  Future<void> delete(AuthContext actor, int id) async {
    actor.require(Perm.recordsDelete);
    await _db.transaction((txn) async {
      await txn.delete('expenses', where: 'id = ?', whereArgs: <Object?>[id]);
      await _audit.log(txn, actor: actor, action: 'expense_deleted', entity: 'expense', entityId: id);
    });
  }

  Future<double> totalBetween(DateTime from, DateTime to, {int? categoryId}) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT COALESCE(SUM(amount), 0) AS total FROM expenses
      WHERE expense_date BETWEEN ? AND ? ${categoryId == null ? '' : 'AND expense_category_id = ?'}
      ''',
      <Object?>[Formatters.isoDate(from), Formatters.isoDate(to), if (categoryId != null) categoryId],
    );
    return roundMoney(asDouble(rows.first['total']));
  }

  Future<List<Map<String, Object?>>> byCategory(DateTime from, DateTime to) async {
    return _db.db.rawQuery(
      '''
      SELECT COALESCE(c.name, 'Uncategorised') AS category_name, SUM(e.amount) AS total, COUNT(*) AS entries
      FROM expenses e LEFT JOIN expense_categories c ON c.id = e.expense_category_id
      WHERE e.expense_date BETWEEN ? AND ?
      GROUP BY c.id ORDER BY total DESC
      ''',
      <Object?>[Formatters.isoDate(from), Formatters.isoDate(to)],
    );
  }

  Future<List<Map<String, Object?>>> reportRows({required DateTime from, required DateTime to}) async {
    return _db.db.rawQuery(
      '''
      SELECT e.expense_date, e.title, COALESCE(c.name, '—') AS category_name, e.amount, e.payment_method,
             COALESCE(u.full_name, '—') AS recorded_by
      FROM expenses e
      LEFT JOIN expense_categories c ON c.id = e.expense_category_id
      LEFT JOIN users u ON u.id = e.recorded_by
      WHERE e.expense_date BETWEEN ? AND ? ORDER BY e.expense_date DESC
      ''',
      <Object?>[Formatters.isoDate(from), Formatters.isoDate(to)],
    );
  }
}
