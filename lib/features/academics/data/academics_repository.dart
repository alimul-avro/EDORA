import 'package:sqflite_common/sqlite_api.dart';

import '../../../core/database/app_database.dart';
import '../../../core/security/permissions.dart';
import '../../../core/services/audit_service.dart';
import '../../../core/utils/app_exceptions.dart';
import '../../../core/utils/folders.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/academic.dart';
import '../../../shared/models/examination.dart';
import '../../../shared/models/map_utils.dart';
import '../../../shared/models/people.dart';

/// Academic structure: sessions, classes, sections, subjects, enrollment,
/// promotion and the configurable grading/exam-type catalogues.
class AcademicsRepository {
  AcademicsRepository(this._db, this._audit);

  final AppDatabase _db;
  final AuditService _audit;

  // ---------------------------------------------------------------- sessions

  Future<List<AcademicSession>> sessions() async {
    final rows = await _db.db.query('academic_sessions', orderBy: 'start_date DESC');
    return rows.map(AcademicSession.fromMap).toList(growable: false);
  }

  Future<AcademicSession?> currentSession() async {
    final rows = await _db.db.query('academic_sessions', where: 'is_current = 1', limit: 1);
    if (rows.isEmpty) return null;
    return AcademicSession.fromMap(rows.first);
  }

  Future<int> createSession(
    AuthContext actor, {
    required String name,
    required DateTime startDate,
    required DateTime endDate,
    bool makeCurrent = false,
  }) async {
    actor.require(Perm.academicsManage);
    if (name.trim().isEmpty) throw const ValidationException(ValidationMsgs.required);
    if (endDate.isBefore(startDate)) throw const ValidationException(ValidationMsgs.dateOrder);
    return _db.transaction((txn) async {
      final id = await txn.insert('academic_sessions', <String, Object?>{
        'name': name.trim(),
        'start_date': Formatters.isoDate(startDate),
        'end_date': Formatters.isoDate(endDate),
        'is_current': 0,
        'is_closed': 0,
        'created_at': nowStamp(),
      });
      if (makeCurrent) await _setCurrent(txn, id);
      await _audit.log(txn, actor: actor, action: 'session_created', entity: 'academic_session', entityId: id);
      return id;
    });
  }

  Future<void> setCurrentSession(AuthContext actor, int sessionId) async {
    actor.require(Perm.academicsManage);
    await _db.transaction((txn) async {
      final rows = await txn.query('academic_sessions', where: 'id = ? AND is_closed = 0', whereArgs: <Object?>[sessionId]);
      if (rows.isEmpty) throw const ConflictException('academics.sessionClosed');
      await _setCurrent(txn, sessionId);
      await _audit.log(txn, actor: actor, action: 'session_current', entity: 'academic_session', entityId: sessionId);
    });
  }

  Future<void> _setCurrent(Transaction txn, int sessionId) async {
    await txn.update('academic_sessions', <String, Object?>{'is_current': 0});
    await txn.update(
      'academic_sessions',
      <String, Object?>{'is_current': 1},
      where: 'id = ?',
      whereArgs: <Object?>[sessionId],
    );
  }

  Future<void> closeSession(AuthContext actor, int sessionId) async {
    actor.require(Perm.academicsManage);
    await _db.transaction((txn) async {
      await txn.update(
        'academic_sessions',
        <String, Object?>{'is_closed': 1, 'is_current': 0},
        where: 'id = ?',
        whereArgs: <Object?>[sessionId],
      );
      await _audit.log(txn, actor: actor, action: 'session_closed', entity: 'academic_session', entityId: sessionId);
    });
  }

  // ------------------------------------------------------------ classes etc.

  Future<List<SchoolClass>> classes() async {
    final rows = await _db.db.rawQuery('''
      SELECT c.*, (SELECT COUNT(*) FROM students s
                   WHERE s.current_class_id = c.id AND s.status = 'active') AS student_count
      FROM classes c ORDER BY c.level_order, c.name COLLATE NOCASE
    ''');
    final sections = await this.sections();
    return rows.map((row) {
      final id = asInt(row['id']);
      return SchoolClass(
        id: id,
        name: asString(row['name']),
        code: asStringOrNull(row['code']),
        levelOrder: asInt(row['level_order']),
        description: asStringOrNull(row['description']),
        studentCount: asInt(row['student_count']),
        sections: sections.where((s) => s.classId == id).toList(growable: false),
      );
    }).toList(growable: false);
  }

  Future<List<Section>> sections({int? classId}) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT s.*, c.name AS class_name FROM sections s
      JOIN classes c ON c.id = s.class_id
      ${classId == null ? '' : 'WHERE s.class_id = ?'}
      ORDER BY c.level_order, c.name, s.name
      ''',
      classId == null ? null : <Object?>[classId],
    );
    return rows.map(Section.fromMap).toList(growable: false);
  }

  Future<List<Subject>> subjects({int? classId}) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT s.*, c.name AS class_name FROM subjects s
      LEFT JOIN classes c ON c.id = s.class_id
      ${classId == null ? '' : 'WHERE s.class_id = ? OR s.class_id IS NULL'}
      ORDER BY c.level_order, s.name COLLATE NOCASE
      ''',
      classId == null ? null : <Object?>[classId],
    );
    return rows.map(Subject.fromMap).toList(growable: false);
  }

  Future<int> saveClass(
    AuthContext actor, {
    int? id,
    required String name,
    String? code,
    int levelOrder = 0,
    String? description,
  }) async {
    actor.require(Perm.academicsManage);
    if (name.trim().isEmpty) throw const ValidationException(ValidationMsgs.required);
    return _db.transaction((txn) async {
      final values = <String, Object?>{
        'name': name.trim(),
        'code': code?.trim(),
        'level_order': levelOrder,
        'description': description,
      };
      if (id == null) {
        final newId = await txn.insert('classes', <String, Object?>{...values, 'created_at': nowStamp()});
        await _audit.log(txn, actor: actor, action: 'class_created', entity: 'class', entityId: newId);
        return newId;
      }
      await txn.update('classes', values, where: 'id = ?', whereArgs: <Object?>[id]);
      await _audit.log(txn, actor: actor, action: 'class_updated', entity: 'class', entityId: id);
      return id;
    });
  }

  Future<int> saveSection(
    AuthContext actor, {
    int? id,
    required int classId,
    required String name,
    int? capacity,
    String? room,
  }) async {
    actor.require(Perm.academicsManage);
    if (name.trim().isEmpty) throw const ValidationException(ValidationMsgs.required);
    try {
      return await _db.transaction((txn) async {
        final values = <String, Object?>{
          'class_id': classId,
          'name': name.trim(),
          'capacity': capacity,
          'room': room,
        };
        if (id == null) {
          final newId = await txn.insert('sections', <String, Object?>{...values, 'created_at': nowStamp()});
          await _audit.log(txn, actor: actor, action: 'section_created', entity: 'section', entityId: newId);
          return newId;
        }
        await txn.update('sections', values, where: 'id = ?', whereArgs: <Object?>[id]);
        await _audit.log(txn, actor: actor, action: 'section_updated', entity: 'section', entityId: id);
        return id;
      });
    } on DatabaseException catch (error) {
      if ('$error'.contains('UNIQUE')) throw const ConflictException('validation.duplicate');
      rethrow;
    }
  }

  Future<int> saveSubject(
    AuthContext actor, {
    int? id,
    required String name,
    String? code,
    int? classId,
    bool isElective = false,
    double fullMark = 100,
    double passMark = 33,
  }) async {
    actor.require(Perm.academicsManage);
    if (name.trim().isEmpty) throw const ValidationException(ValidationMsgs.required);
    if (passMark > fullMark) throw const ValidationException(ValidationMsgs.range);
    return _db.transaction((txn) async {
      final values = <String, Object?>{
        'name': name.trim(),
        'code': code?.trim(),
        'class_id': classId,
        'is_elective': isElective ? 1 : 0,
        'full_mark': fullMark,
        'pass_mark': passMark,
      };
      if (id == null) {
        final newId = await txn.insert('subjects', <String, Object?>{...values, 'created_at': nowStamp()});
        await _audit.log(txn, actor: actor, action: 'subject_created', entity: 'subject', entityId: newId);
        return newId;
      }
      await txn.update('subjects', values, where: 'id = ?', whereArgs: <Object?>[id]);
      await _audit.log(txn, actor: actor, action: 'subject_updated', entity: 'subject', entityId: id);
      return id;
    });
  }

  Future<void> deletePortion(AuthContext actor, String table, int id) async {
    actor.require(Perm.recordsDelete);
    final safeTables = <String>{'classes', 'sections', 'subjects'};
    if (!safeTables.contains(table)) throw const ValidationException(ValidationMsgs.range);
    try {
      await _db.transaction((txn) async {
        await txn.delete(table, where: 'id = ?', whereArgs: <Object?>[id]);
        await _audit.log(txn, actor: actor, action: 'deleted', entity: table, entityId: id);
      });
    } on DatabaseException catch (error) {
      if ('$error'.contains('FOREIGN KEY')) throw const ConflictException('error.deleteBlocked');
      rethrow;
    }
  }

  // -------------------------------------------------------------- lookups

  Future<List<LookupOption>> classOptions() async {
    final rows = await _db.db.query('classes', orderBy: 'level_order, name');
    return rows.map((r) => LookupOption(id: asInt(r['id']), label: asString(r['name']))).toList(growable: false);
  }

  Future<List<LookupOption>> sectionOptions({int? classId}) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT s.id, s.class_id, c.name || ' · ' || s.name AS label
      FROM sections s JOIN classes c ON c.id = s.class_id
      ${classId == null ? '' : 'WHERE s.class_id = ?'}
      ORDER BY c.level_order, c.name, s.name
      ''',
      classId == null ? null : <Object?>[classId],
    );
    return rows
        .map((r) => LookupOption(id: asInt(r['id']), label: asString(r['label']), parentId: asInt(r['class_id'])))
        .toList(growable: false);
  }

  Future<List<LookupOption>> subjectOptions({int? classId}) async {
    final subjects = await this.subjects(classId: classId);
    return subjects.map((s) => LookupOption(id: s.id, label: s.name, extra: s.fullMark)).toList(growable: false);
  }

  Future<List<LookupOption>> gradingSystemOptions() async {
    final rows = await _db.db.query('grading_systems', orderBy: 'is_default DESC, name');
    return rows.map((r) => LookupOption(id: asInt(r['id']), label: asString(r['name']))).toList(growable: false);
  }

  Future<List<GradingSystem>> gradingSystems() async {
    final systems = await _db.db.query('grading_systems', orderBy: 'is_default DESC, name');
    final scales = await _db.db.query('grade_scales', orderBy: 'min_percent DESC');
    return systems.map((row) {
      final id = asInt(row['id']);
      final system = GradingSystem.fromMap(row);
      return GradingSystem(
        id: system.id,
        name: system.name,
        isDefault: system.isDefault,
        description: system.description,
        scales: scales
            .where((s) => asInt(s['system_id']) == id)
            .map(GradeScale.fromMap)
            .toList(growable: false),
      );
    }).toList(growable: false);
  }

  Future<List<ExamType>> examTypes() async {
    final rows = await _db.db.query('exam_types', orderBy: 'id');
    return rows.map(ExamType.fromMap).toList(growable: false);
  }

  Future<int> saveExamType(AuthContext actor, {int? id, required String name, double weight = 100}) async {
    actor.require(Perm.academicsManage);
    if (name.trim().isEmpty) throw const ValidationException(ValidationMsgs.required);
    if (id == null) {
      return _db.db.insert('exam_types', <String, Object?>{'name': name.trim(), 'weight': weight});
    }
    await _db.db.update('exam_types', <String, Object?>{'name': name.trim(), 'weight': weight}, where: 'id = ?', whereArgs: <Object?>[id]);
    return id;
  }

  Future<int> saveGradingSystem(
    AuthContext actor, {
    int? id,
    required String name,
    String? description,
    required List<GradeScale> scales,
    bool makeDefault = false,
  }) async {
    actor.require(Perm.academicsManage);
    if (name.trim().isEmpty) throw const ValidationException(ValidationMsgs.required);
    if (scales.isEmpty) throw const ValidationException(ValidationMsgs.required);
    return _db.transaction((txn) async {
      final systemId = id ??
          await txn.insert('grading_systems', <String, Object?>{
            'name': name.trim(),
            'description': description,
            'is_default': 0,
            'created_at': nowStamp(),
          });
      if (id != null) {
        await txn.update(
          'grading_systems',
          <String, Object?>{'name': name.trim(), 'description': description},
          where: 'id = ?',
          whereArgs: <Object?>[id],
        );
      }
      await txn.delete('grade_scales', where: 'system_id = ?', whereArgs: <Object?>[systemId]);
      for (var i = 0; i < scales.length; i++) {
        final scale = scales[i];
        await txn.insert('grade_scales', <String, Object?>{
          'system_id': systemId,
          'grade': scale.grade,
          'min_percent': scale.minPercent,
          'max_percent': scale.maxPercent,
          'gpa': scale.gpa,
          'remarks': scale.remarks,
          'sort_order': i,
        });
      }
      if (makeDefault) {
        await txn.update('grading_systems', <String, Object?>{'is_default': 0});
        await txn.update('grading_systems', <String, Object?>{'is_default': 1}, where: 'id = ?', whereArgs: <Object?>[systemId]);
      }
      await _audit.log(txn, actor: actor, action: 'grading_system_saved', entity: 'grading_system', entityId: systemId);
      return systemId;
    });
  }

  // ----------------------------------------------------------- enrollment

  Future<List<Enrollment>> enrollments({int? sessionId, int? sectionId, String? search}) async {
    final clauses = <String>[];
    final args = <Object?>[];
    if (sessionId != null) {
      clauses.add('e.session_id = ?');
      args.add(sessionId);
    }
    if (sectionId != null) {
      clauses.add('e.section_id = ?');
      args.add(sectionId);
    }
    if (search != null && search.trim().isNotEmpty) {
      clauses.add('(s.full_name LIKE ? OR s.student_uid LIKE ? OR s.admission_no LIKE ?)');
      final like = '%${search.trim()}%';
      args.addAll(<Object?>[like, like, like]);
    }
    final rows = await _db.db.rawQuery(
      '''
      SELECT e.*, s.full_name AS student_name, s.student_uid AS student_uid,
             c.name AS class_name, sec.name AS section_name, ses.name AS session_name
      FROM enrollments e
      JOIN students s ON s.id = e.student_id
      JOIN classes c ON c.id = e.class_id
      LEFT JOIN sections sec ON sec.id = e.section_id
      JOIN academic_sessions ses ON ses.id = e.session_id
      ${clauses.isEmpty ? '' : 'WHERE ${clauses.join(' AND ')}'}
      ORDER BY c.level_order, sec.name, e.roll_no, s.full_name
      ''',
      args.isEmpty ? null : args,
    );
    return rows.map(Enrollment.fromMap).toList(growable: false);
  }

  Future<int> enrollStudent(
    AuthContext actor, {
    required int studentId,
    required int sessionId,
    required int classId,
    int? sectionId,
    int? rollNo,
    bool replaceExisting = false,
  }) async {
    actor.requireAny(<String>[Perm.studentsManage, Perm.academicsManage]);
    return _db.transaction((txn) async {
      final existing = await txn.query(
        'enrollments',
        columns: <String>['id'],
        where: 'student_id = ? AND session_id = ?',
        whereArgs: <Object?>[studentId, sessionId],
      );
      if (existing.isNotEmpty && !replaceExisting) {
        throw const ConflictException('validation.duplicate', detail: 'student already enrolled in this session');
      }
      final resolvedRoll = rollNo ?? await _nextRoll(txn, sessionId: sessionId, sectionId: sectionId);
      int id;
      if (existing.isEmpty) {
        id = await txn.insert('enrollments', <String, Object?>{
          'student_id': studentId,
          'session_id': sessionId,
          'class_id': classId,
          'section_id': sectionId,
          'roll_no': resolvedRoll,
          'status': 'enrolled',
          'enrolled_on': nowDate(),
        });
      } else {
        id = asInt(existing.first['id']);
        await txn.update(
          'enrollments',
          <String, Object?>{
            'class_id': classId,
            'section_id': sectionId,
            'roll_no': resolvedRoll,
            'status': 'enrolled',
          },
          where: 'id = ?',
          whereArgs: <Object?>[id],
        );
      }
      await txn.update(
        'students',
        <String, Object?>{
          'current_class_id': classId,
          'current_section_id': sectionId,
          'updated_at': nowStamp(),
        },
        where: 'id = ?',
        whereArgs: <Object?>[studentId],
      );
      await _audit.log(txn, actor: actor, action: 'enrolled', entity: 'enrollment', entityId: id);
      return id;
    });
  }

  Future<int?> _nextRoll(Transaction txn, {required int sessionId, int? sectionId}) async {
    if (sectionId == null) return null;
    final rows = await txn.rawQuery(
      'SELECT COALESCE(MAX(roll_no), 0) + 1 AS next FROM enrollments WHERE session_id = ? AND section_id = ?',
      <Object?>[sessionId, sectionId],
    );
    return rows.isEmpty ? 1 : asInt(rows.first['next'], 1);
  }

  /// Promotes every enrolled student of [fromClassId] into [toClassId] for the
  /// next session, keeping the original enrollment row (history preserved).
  Future<int> promote(
    AuthContext actor, {
    required int fromSessionId,
    required int fromClassId,
    required int toSessionId,
    required int toClassId,
    int? toSectionId,
  }) async {
    actor.require(Perm.academicsManage);
    if (fromSessionId == toSessionId) {
      throw const ValidationException(ValidationMsgs.range, detail: 'promotion needs a different session');
    }
    return _db.transaction((txn) async {
      final rows = await txn.query(
        'enrollments',
        where: 'session_id = ? AND class_id = ? AND status = ?',
        whereArgs: <Object?>[fromSessionId, fromClassId, 'enrolled'],
      );
      var promoted = 0;
      for (final row in rows) {
        final studentId = asInt(row['student_id']);
        final duplicate = await txn.query(
          'enrollments',
          columns: <String>['id'],
          where: 'student_id = ? AND session_id = ?',
          whereArgs: <Object?>[studentId, toSessionId],
        );
        if (duplicate.isNotEmpty) continue;
        await txn.insert('enrollments', <String, Object?>{
          'student_id': studentId,
          'session_id': toSessionId,
          'class_id': toClassId,
          'section_id': toSectionId,
          'roll_no': await _nextRoll(txn, sessionId: toSessionId, sectionId: toSectionId),
          'status': 'enrolled',
          'enrolled_on': nowDate(),
        });
        await txn.update(
          'enrollments',
          <String, Object?>{'status': 'promoted', 'completed_on': nowDate()},
          where: 'id = ?',
          whereArgs: <Object?>[asInt(row['id'])],
        );
        await txn.update(
          'students',
          <String, Object?>{
            'current_class_id': toClassId,
            'current_section_id': toSectionId,
            'updated_at': nowStamp(),
          },
          where: 'id = ?',
          whereArgs: <Object?>[studentId],
        );
        promoted++;
      }
      await _audit.log(txn, actor: actor, action: 'promotion', entity: 'enrollment', details: '$promoted students');
      return promoted;
    });
  }

  Future<void> assignClassTeacher(
    AuthContext actor, {
    required int sessionId,
    required int sectionId,
    required int employeeId,
  }) async {
    actor.require(Perm.academicsManage);
    await _db.transaction((txn) async {
      await txn.insert(
        'section_teachers',
        <String, Object?>{'session_id': sessionId, 'section_id': sectionId, 'employee_id': employeeId},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await _audit.log(txn, actor: actor, action: 'class_teacher_set', entity: 'section', entityId: sectionId);
    });
  }

  Future<Map<int, String>> classTeachers(int sessionId) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT st.section_id, e.full_name FROM section_teachers st
      JOIN employees e ON e.id = st.employee_id WHERE st.session_id = ?
      ''',
      <Object?>[sessionId],
    );
    return <int, String>{for (final row in rows) asInt(row['section_id']): asString(row['full_name'])};
  }

  Future<List<PersonRef>> studentRefs({String? search, int limit = 300}) async {
    final like = '%${(search ?? '').trim()}%';
    final rows = await _db.db.rawQuery(
      '''
      SELECT id, full_name, student_uid, admission_no FROM students
      WHERE status != 'archived' AND (full_name LIKE ? OR student_uid LIKE ? OR admission_no LIKE ?)
      ORDER BY full_name COLLATE NOCASE LIMIT ?
      ''',
      <Object?>[like, like, like, limit],
    );
    return rows
        .map((r) => PersonRef(
              id: asInt(r['id']),
              label: asString(r['full_name']),
              sublabel: asString(r['student_uid']),
            ))
        .toList(growable: false);
  }
}
