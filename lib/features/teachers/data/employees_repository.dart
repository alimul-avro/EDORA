import 'package:sqflite_common/sqlite_api.dart';

import '../../../core/database/app_database.dart';
import '../../../core/security/permissions.dart';
import '../../../core/services/audit_service.dart';
import '../../../core/utils/app_exceptions.dart';
import '../../../core/utils/folders.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/academic.dart';
import '../../../shared/models/finance.dart';
import '../../../shared/models/map_utils.dart';
import '../../../shared/models/people.dart';

/// Teachers and non-teaching staff share one table (`employees.type`), which
/// keeps payroll and timetable logic identical for both.
class EmployeesRepository {
  EmployeesRepository(this._db, this._audit);

  final AppDatabase _db;
  final AuditService _audit;

  Future<List<Employee>> list({
    String? type,
    String? search,
    String? status,
  }) async {
    final clauses = <String>[];
    final args = <Object?>[];
    if (type != null && type.isNotEmpty) {
      clauses.add('e.type = ?');
      args.add(type);
    }
    if (status != null && status.isNotEmpty && status != 'all') {
      clauses.add('e.employment_status = ?');
      args.add(status);
    }
    if (search != null && search.trim().isNotEmpty) {
      clauses.add('(e.full_name LIKE ? OR e.employee_code LIKE ? OR e.phone LIKE ? OR e.designation LIKE ?)');
      final like = '%${search.trim()}%';
      args.addAll(<Object?>[like, like, like, like]);
    }
    final rows = await _db.db.rawQuery(
      '''
      SELECT e.*,
        (SELECT GROUP_CONCAT(s.name, '|') FROM employee_subjects es
          JOIN subjects s ON s.id = es.subject_id WHERE es.employee_id = e.id) AS subject_names,
        (SELECT c2.name || ' · ' || sec2.name FROM section_teachers st
          JOIN sections sec2 ON sec2.id = st.section_id
          JOIN classes c2 ON c2.id = sec2.class_id
          WHERE st.employee_id = e.id LIMIT 1) AS class_teacher_of
      FROM employees e
      ${clauses.isEmpty ? '' : 'WHERE ${clauses.join(' AND ')}'}
      ORDER BY e.type, e.full_name COLLATE NOCASE
      ''',
      args.isEmpty ? null : args,
    );
    return rows.map(Employee.fromMap).toList(growable: false);
  }

  Future<Employee?> byId(int id) async {
    final rows = await _db.db.query('employees', where: 'id = ?', whereArgs: <Object?>[id]);
    return rows.isEmpty ? null : Employee.fromMap(rows.first);
  }

  Future<int> nextEmployeeCode({String prefix = 'EMP'}) async {
    final rows = await _db.db.rawQuery('SELECT COUNT(*) AS c FROM employees');
    final next = asInt(rows.first['c']) + 1;
    return next; // numeric part only; the code is composed below
  }

  Future<String> previewEmployeeCode({String prefix = 'EMP'}) async {
    final rows = await _db.db.rawQuery('SELECT COUNT(*) AS c FROM employees');
    return '$prefix-${DateTime.now().year}-${(asInt(rows.first['c']) + 1).toString().padLeft(3, '0')}';
  }

  Future<int> create(
    AuthContext actor, {
    required String fullName,
    required String designation,
    required String type,
    String? department,
    String? employeeCode,
    DateTime? joiningDate,
    String? phone,
    String? email,
    String? address,
    String? qualification,
    double basicSalary = 0,
    String? gender,
    DateTime? dob,
    String? employmentStatus = 'active',
  }) async {
    actor.require(Perm.employeesManage);
    if (fullName.trim().isEmpty || designation.trim().isEmpty) {
      throw const ValidationException(ValidationMsgs.required);
    }
    final stamp = nowStamp();
    return _db.transaction((txn) async {
      final code = employeeCode?.trim().isNotEmpty == true
          ? employeeCode!.trim()
          : await _generateCode(txn);
      final id = await txn.insert('employees', <String, Object?>{
        'employee_code': code,
        'full_name': fullName.trim(),
        'designation': designation.trim(),
        'department': department,
        'type': type,
        'employment_status': employmentStatus ?? 'active',
        'joining_date': joiningDate == null ? null : Formatters.isoDate(joiningDate),
        'dob': dob == null ? null : Formatters.isoDate(dob),
        'gender': gender,
        'phone': phone,
        'email': email,
        'address': address,
        'qualification': qualification,
        'basic_salary': basicSalary,
        'created_at': stamp,
        'updated_at': stamp,
      });
      if (basicSalary > 0) {
        await txn.insert('salary_structures', <String, Object?>{
          'employee_id': id,
          'basic': basicSalary,
          'updated_at': stamp,
        });
      }
      await _audit.log(txn, actor: actor, action: 'employee_created', entity: 'employee', entityId: id, details: code);
      return id;
    });
  }

  Future<String> _generateCode(Transaction txn) async {
    final year = DateTime.now().year;
    var index = await txn.rawQuery('SELECT COUNT(*) AS c FROM employees');
    var attempt = asInt(index.first['c']) + 1;
    while (true) {
      final code = 'EMP-$year-${attempt.toString().padLeft(3, '0')}';
      final existing = await txn.query('employees', columns: <String>['id'], where: 'employee_code = ?', whereArgs: <Object?>[code]);
      if (existing.isEmpty) return code;
      attempt++;
    }
  }

  Future<void> update(
    AuthContext actor,
    int id, {
    required String fullName,
    required String designation,
    required String type,
    String? department,
    DateTime? joiningDate,
    String? phone,
    String? email,
    String? address,
    String? qualification,
    double basicSalary = 0,
    String? gender,
    DateTime? dob,
    String? employmentStatus,
  }) async {
    actor.require(Perm.employeesManage);
    await _db.transaction((txn) async {
      await txn.update(
        'employees',
        <String, Object?>{
          'full_name': fullName.trim(),
          'designation': designation.trim(),
          'department': department,
          'type': type,
          'employment_status': employmentStatus ?? 'active',
          'joining_date': joiningDate == null ? null : Formatters.isoDate(joiningDate),
          'dob': dob == null ? null : Formatters.isoDate(dob),
          'gender': gender,
          'phone': phone,
          'email': email,
          'address': address,
          'qualification': qualification,
          'basic_salary': basicSalary,
          'updated_at': nowStamp(),
        },
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
      await _audit.log(txn, actor: actor, action: 'employee_updated', entity: 'employee', entityId: id);
    });
  }

  Future<void> setEmploymentStatus(AuthContext actor, int id, String status) async {
    actor.require(Perm.employeesManage);
    const allowed = <String>{'active', 'on_leave', 'resigned', 'terminated'};
    if (!allowed.contains(status)) throw const ValidationException(ValidationMsgs.range);
    await _db.transaction((txn) async {
      await txn.update(
        'employees',
        <String, Object?>{'employment_status': status, 'updated_at': nowStamp()},
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
      await _audit.log(txn, actor: actor, action: 'employee_status', entity: 'employee', entityId: id, details: status);
    });
  }

  Future<void> setSubjects(AuthContext actor, int employeeId, List<int> subjectIds) async {
    actor.require(Perm.employeesManage);
    await _db.transaction((txn) async {
      await txn.delete('employee_subjects', where: 'employee_id = ?', whereArgs: <Object?>[employeeId]);
      for (final subjectId in subjectIds) {
        await txn.insert(
          'employee_subjects',
          <String, Object?>{'employee_id': employeeId, 'subject_id': subjectId},
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      await _audit.log(txn, actor: actor, action: 'employee_subjects', entity: 'employee', entityId: employeeId);
    });
  }

  Future<List<LookupOption>> teacherOptions() async {
    final rows = await _db.db.query(
      'employees',
      where: 'type = ? AND employment_status = ?',
      whereArgs: <Object?>['teacher', 'active'],
      orderBy: 'full_name',
    );
    return rows
        .map((r) => LookupOption(id: asInt(r['id']), label: asString(r['full_name']), extra: null))
        .toList(growable: false);
  }

  Future<List<LookupOption>> employeeOptions({String? type}) async {
    final rows = await _db.db.query(
      'employees',
      where: type == null ? null : 'type = ?',
      whereArgs: type == null ? null : <Object?>[type],
      orderBy: 'full_name',
    );
    return rows.map((r) => LookupOption(id: asInt(r['id']), label: asString(r['full_name']))).toList(growable: false);
  }

  // ------------------------------------------------------------ salary setup

  Future<SalaryStructure?> salaryStructure(int employeeId) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT s.*, e.full_name AS employee_name, e.designation FROM salary_structures s
      JOIN employees e ON e.id = s.employee_id WHERE s.employee_id = ?
      ''',
      <Object?>[employeeId],
    );
    return rows.isEmpty ? null : SalaryStructure.fromMap(rows.first);
  }

  Future<List<SalaryStructure>> salaryStructures() async {
    final rows = await _db.db.rawQuery('''
      SELECT s.*, e.full_name AS employee_name, e.designation FROM salary_structures s
      JOIN employees e ON e.id = s.employee_id ORDER BY e.full_name
    ''');
    return rows.map(SalaryStructure.fromMap).toList(growable: false);
  }

  Future<void> saveSalaryStructure(
    AuthContext actor,
    SalaryStructure structure, {
    bool allowPayroll = false,
  }) async {
    actor.requireAny(<String>[Perm.payrollManage, Perm.employeesManage]);
    await _db.transaction((txn) async {
      final values = <String, Object?>{
        'employee_id': structure.employeeId,
        'basic': structure.basic,
        'house_allowance': structure.houseAllowance,
        'transport_allowance': structure.transportAllowance,
        'medical_allowance': structure.medicalAllowance,
        'other_allowance': structure.otherAllowance,
        'tax_deduction': structure.taxDeduction,
        'provident_fund': structure.providentFund,
        'other_deduction': structure.otherDeduction,
        'updated_at': nowStamp(),
      };
      await txn.insert('salary_structures', values, conflictAlgorithm: ConflictAlgorithm.replace);
      await txn.update(
        'employees',
        <String, Object?>{'basic_salary': structure.basic, 'updated_at': nowStamp()},
        where: 'id = ?',
        whereArgs: <Object?>[structure.employeeId],
      );
      await _audit.log(
        txn,
        actor: actor,
        action: 'salary_structure_saved',
        entity: 'employee',
        entityId: structure.employeeId,
      );
    });
  }
}
