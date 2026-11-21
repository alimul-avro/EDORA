import 'dart:convert';

import 'package:sqflite_common/sqlite_api.dart';

import '../security/permissions.dart';
import '../utils/folders.dart';
import '../utils/formatters.dart';

/// First-run configuration data. Only structural defaults are seeded — roles,
/// grading systems, exam types and category names — never students, payments or
/// other fake transactional records.
abstract final class SeedData {
  static Future<void> ensure(Database db) async {
    await db.transaction((txn) async {
      await _seedRoles(txn);
      await _seedGrading(txn);
      await _seedExamTypes(txn);
      await _seedCategories(txn);
    });
  }

  static Future<void> _seedRoles(Transaction txn) async {
    final stamp = nowStamp();
    for (final role in kDefaultRoles) {
      final existing = await txn.query('roles', columns: <String>['id'], where: 'code = ?', whereArgs: <Object?>[role.code]);
      if (existing.isNotEmpty) continue;
      await txn.insert('roles', <String, Object?>{
        'code': role.code,
        'name': role.name,
        'description': role.description,
        'permissions': jsonEncode(role.permissions),
        'is_system': 1,
        'created_at': stamp,
      });
    }
  }

  static Future<void> _seedGrading(Transaction txn) async {
    final stamp = nowStamp();
    final systems = <String, List<List<Object?>>>{
      // name -> [grade, min%, max%, gpa, remarks]
      'Bangladesh GPA (5.00)': <List<Object?>>[
        <Object?>['A+', 80.0, 100.0, 5.00, 'Outstanding'],
        <Object?>['A', 70.0, 79.99, 4.00, 'Excellent'],
        <Object?>['A-', 60.0, 69.99, 3.50, 'Very good'],
        <Object?>['B', 50.0, 59.99, 3.00, 'Good'],
        <Object?>['C', 40.0, 49.99, 2.00, 'Satisfactory'],
        <Object?>['D', 33.0, 39.99, 1.00, 'Pass'],
        <Object?>['F', 0.0, 32.99, 0.00, 'Fail'],
      ],
      'Percentage (letter)': <List<Object?>>[
        <Object?>['A', 80.0, 100.0, 4.00, 'Excellent'],
        <Object?>['B', 70.0, 79.99, 3.00, 'Very good'],
        <Object?>['C', 60.0, 69.99, 2.00, 'Good'],
        <Object?>['D', 50.0, 59.99, 1.00, 'Satisfactory'],
        <Object?>['F', 0.0, 49.99, 0.00, 'Fail'],
      ],
    };
    var index = 0;
    for (final entry in systems.entries) {
      final existing = await txn.query('grading_systems', columns: <String>['id'], where: 'name = ?', whereArgs: <Object?>[entry.key]);
      int systemId;
      if (existing.isEmpty) {
        systemId = await txn.insert('grading_systems', <String, Object?>{
          'name': entry.key,
          'is_default': index == 0 ? 1 : 0,
          'description': index == 0 ? 'Standard Bangladeshi GPA scale' : 'Simple letter-grade scale',
          'created_at': stamp,
        });
      } else {
        systemId = existing.first['id'] as int;
      }
      for (var i = 0; i < entry.value.length; i++) {
        final row = entry.value[i];
        final grade = row[0]! as String;
        final duplicate = await txn.query(
          'grade_scales',
          columns: <String>['id'],
          where: 'system_id = ? AND grade = ?',
          whereArgs: <Object?>[systemId, grade],
        );
        if (duplicate.isNotEmpty) continue;
        await txn.insert('grade_scales', <String, Object?>{
          'system_id': systemId,
          'grade': grade,
          'min_percent': row[1],
          'max_percent': row[2],
          'gpa': row[3],
          'remarks': row[4],
          'sort_order': i,
        });
      }
      index++;
    }
  }

  static Future<void> _seedExamTypes(Transaction txn) async {
    const types = <List<Object?>>[
      <Object?>['First Term', 30.0],
      <Object?>['Mid Term', 30.0],
      <Object?>['Final', 40.0],
    ];
    for (final type in types) {
      final existing = await txn.query('exam_types', columns: <String>['id'], where: 'name = ?', whereArgs: <Object?>[type[0]]);
      if (existing.isNotEmpty) continue;
      await txn.insert('exam_types', <String, Object?>{'name': type[0], 'weight': type[1]});
    }
  }

  static Future<void> _seedCategories(Transaction txn) async {
    final stamp = nowStamp();
    final feeCategories = <List<String>>[
      <String>['Tuition Fee', 'monthly'],
      <String>['Admission Fee', 'one_time'],
      <String>['Examination Fee', 'annual'],
      <String>['Transport Fee', 'monthly'],
    ];
    for (final category in feeCategories) {
      final existing =
          await txn.query('fee_categories', columns: <String>['id'], where: 'name = ?', whereArgs: <Object?>[category[0]]);
      if (existing.isNotEmpty) continue;
      await txn.insert('fee_categories', <String, Object?>{
        'name': category[0],
        'frequency': category[1],
        'is_active': 1,
        'created_at': stamp,
      });
    }
    const expenseCategories = <String>['Salary', 'Utilities', 'Maintenance', 'Supplies', 'Transport'];
    for (final name in expenseCategories) {
      final existing =
          await txn.query('expense_categories', columns: <String>['id'], where: 'name = ?', whereArgs: <Object?>[name]);
      if (existing.isNotEmpty) continue;
      await txn.insert('expense_categories', <String, Object?>{'name': name, 'created_at': stamp});
    }
  }

  /// Default academic session used by the first-run wizard.
  static Future<int> createFirstSession(DatabaseExecutor txn, {DateTime? now}) async {
    final current = now ?? DateTime.now();
    final startYear = current.month >= 6 ? current.year : current.year - 1;
    final name = '$startYear-${startYear + 1}';
    final existing = await txn.query('academic_sessions', columns: <String>['id'], where: 'name = ?', whereArgs: <Object?>[name]);
    if (existing.isNotEmpty) return existing.first['id']! as int;
    return txn.insert('academic_sessions', <String, Object?>{
      'name': name,
      'start_date': Formatters.isoDate(DateTime(startYear, 6, 1)),
      'end_date': Formatters.isoDate(DateTime(startYear + 1, 5, 31)),
      'is_current': 1,
      'is_closed': 0,
      'created_at': nowStamp(),
    });
  }
}
