
import '../../../core/database/app_database.dart';
import '../../../core/security/permissions.dart';
import '../../../core/services/audit_service.dart';
import '../../../core/utils/app_exceptions.dart';
import '../../../core/utils/folders.dart';
import '../../../shared/models/map_utils.dart';

class TimetableSlot {
  const TimetableSlot({
    required this.id,
    required this.sectionId,
    required this.dayOfWeek,
    required this.periodNo,
    required this.startTime,
    required this.endTime,
    this.subjectId,
    this.subjectName,
    this.employeeId,
    this.teacherName,
    this.room,
    this.className,
  });

  final int id;
  final int sectionId;
  final int dayOfWeek;
  final int periodNo;
  final String startTime;
  final String endTime;
  final int? subjectId;
  final String? subjectName;
  final int? employeeId;
  final String? teacherName;
  final String? room;
  final String? className;

  factory TimetableSlot.fromMap(Map<String, Object?> map) => TimetableSlot(
        id: asInt(map['id']),
        sectionId: asInt(map['section_id']),
        dayOfWeek: asInt(map['day_of_week']),
        periodNo: asInt(map['period_no']),
        startTime: asString(map['start_time']),
        endTime: asString(map['end_time']),
        subjectId: asIntOrNull(map['subject_id']),
        subjectName: asStringOrNull(map['subject_name']),
        employeeId: asIntOrNull(map['employee_id']),
        teacherName: asStringOrNull(map['teacher_name']),
        room: asStringOrNull(map['room']),
        className: asStringOrNull(map['class_name']),
      );
}

class TimetableRepository {
  TimetableRepository(this._db, this._audit);

  final AppDatabase _db;
  final AuditService _audit;

  Future<List<TimetableSlot>> slots({required int sessionId, required int sectionId}) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT t.*, s.name AS subject_name, e.full_name AS teacher_name, c.name AS class_name
      FROM timetable_slots t
      LEFT JOIN subjects s ON s.id = t.subject_id
      LEFT JOIN employees e ON e.id = t.employee_id
      JOIN sections sec ON sec.id = t.section_id
      JOIN classes c ON c.id = sec.class_id
      WHERE t.session_id = ? AND t.section_id = ?
      ORDER BY t.day_of_week, t.period_no
      ''',
      <Object?>[sessionId, sectionId],
    );
    return rows.map(TimetableSlot.fromMap).toList(growable: false);
  }

  /// Teacher routine used by the teacher profile and the day view.
  Future<List<TimetableSlot>> teacherSlots({required int sessionId, required int employeeId}) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT t.*, s.name AS subject_name, e.full_name AS teacher_name, c.name AS class_name
      FROM timetable_slots t
      LEFT JOIN subjects s ON s.id = t.subject_id
      LEFT JOIN employees e ON e.id = t.employee_id
      JOIN sections sec ON sec.id = t.section_id
      JOIN classes c ON c.id = sec.class_id
      WHERE t.session_id = ? AND t.employee_id = ?
      ORDER BY t.day_of_week, t.period_no
      ''',
      <Object?>[sessionId, employeeId],
    );
    return rows.map(TimetableSlot.fromMap).toList(growable: false);
  }

  /// Inserts or updates a period. Two conflicts are refused: a teacher already
  /// booked elsewhere in the same slot, and a section already booked.
  Future<int> saveSlot(
    AuthContext actor, {
    int? id,
    required int sessionId,
    required int classId,
    required int sectionId,
    required int dayOfWeek,
    required int periodNo,
    required String startTime,
    required String endTime,
    int? subjectId,
    int? employeeId,
    String? room,
  }) async {
    actor.require(Perm.timetableManage);
    if (!RegExp(r'^\d{2}:\d{2}$').hasMatch(startTime) || !RegExp(r'^\d{2}:\d{2}$').hasMatch(endTime)) {
      throw const ValidationException(ValidationMsgs.range, detail: 'time must be HH:mm');
    }
    if (endTime.compareTo(startTime) <= 0) {
      throw const ValidationException(ValidationMsgs.dateOrder, detail: 'end before start');
    }
    return _db.transaction((txn) async {
      final sectionClash = await txn.query(
        'timetable_slots',
        columns: <String>['id'],
        where: 'session_id = ? AND section_id = ? AND day_of_week = ? AND period_no = ? AND id IS NOT ?',
        whereArgs: <Object?>[sessionId, sectionId, dayOfWeek, periodNo, id],
      );
      if (sectionClash.isNotEmpty) throw const ConflictException('timetable.conflictSection');

      if (employeeId != null) {
        final teacherClash = await txn.query(
          'timetable_slots',
          columns: <String>['id'],
          where: 'session_id = ? AND day_of_week = ? AND period_no = ? AND employee_id = ? AND section_id != ? AND id IS NOT ?',
          whereArgs: <Object?>[sessionId, dayOfWeek, periodNo, employeeId, sectionId, id],
        );
        if (teacherClash.isNotEmpty) throw const ConflictException('timetable.conflictTeacher');
      }

      final values = <String, Object?>{
        'session_id': sessionId,
        'class_id': classId,
        'section_id': sectionId,
        'day_of_week': dayOfWeek,
        'period_no': periodNo,
        'start_time': startTime,
        'end_time': endTime,
        'subject_id': subjectId,
        'employee_id': employeeId,
        'room': room,
      };
      int slotId;
      if (id == null) {
        slotId = await txn.insert('timetable_slots', <String, Object?>{...values, 'created_at': nowStamp()});
      } else {
        await txn.update('timetable_slots', values, where: 'id = ?', whereArgs: <Object?>[id]);
        slotId = id;
      }
      await _audit.log(txn, actor: actor, action: 'timetable_saved', entity: 'timetable_slot', entityId: slotId);
      return slotId;
    });
  }

  Future<void> deleteSlot(AuthContext actor, int id) async {
    actor.require(Perm.timetableManage);
    await _db.transaction((txn) async {
      await txn.delete('timetable_slots', where: 'id = ?', whereArgs: <Object?>[id]);
      await _audit.log(txn, actor: actor, action: 'timetable_deleted', entity: 'timetable_slot', entityId: id);
    });
  }
}
