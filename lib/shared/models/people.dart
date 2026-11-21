import 'package:flutter/foundation.dart';

import '../../core/utils/text_utils.dart';
import 'map_utils.dart';

@immutable
class Student {
  const Student({
    required this.id,
    required this.studentUid,
    required this.admissionNo,
    required this.fullName,
    required this.status,
    this.fullNameBn,
    this.gender,
    this.dob,
    this.bloodGroup,
    this.religion,
    this.phone,
    this.email,
    this.address,
    this.photoPath,
    this.admissionDate,
    this.currentClassId,
    this.currentSectionId,
    this.previousSchool,
    this.className,
    this.sectionName,
  });

  final int id;
  final String studentUid;
  final String admissionNo;
  final String fullName;
  final String status;
  final String? fullNameBn;
  final String? gender;
  final DateTime? dob;
  final String? bloodGroup;
  final String? religion;
  final String? phone;
  final String? email;
  final String? address;
  final String? photoPath;
  final DateTime? admissionDate;
  final int? currentClassId;
  final int? currentSectionId;
  final String? previousSchool;
  final String? className;
  final String? sectionName;

  bool get isActive => status == 'active';

  String get initials => initialsOf(fullName);

  String get classLabel {
    if (className == null) return '—';
    if (sectionName == null || sectionName!.isEmpty) return className!;
    return '$className · $sectionName';
  }

  factory Student.fromMap(Map<String, Object?> map) {
    return Student(
      id: asInt(map['id']),
      studentUid: asString(map['student_uid']),
      admissionNo: asString(map['admission_no']),
      fullName: asString(map['full_name']),
      status: asString(map['status'], 'active'),
      fullNameBn: asStringOrNull(map['full_name_bn']),
      gender: asStringOrNull(map['gender']),
      dob: asDate(map['dob']),
      bloodGroup: asStringOrNull(map['blood_group']),
      religion: asStringOrNull(map['religion']),
      phone: asStringOrNull(map['phone']),
      email: asStringOrNull(map['email']),
      address: asStringOrNull(map['address']),
      photoPath: asStringOrNull(map['photo_path']),
      admissionDate: asDate(map['admission_date']),
      currentClassId: asIntOrNull(map['current_class_id']),
      currentSectionId: asIntOrNull(map['current_section_id']),
      previousSchool: asStringOrNull(map['previous_school']),
      className: asStringOrNull(map['class_name']),
      sectionName: asStringOrNull(map['section_name']),
    );
  }

  Student copyWith({String? status, int? currentClassId, int? currentSectionId}) {
    return Student(
      id: id,
      studentUid: studentUid,
      admissionNo: admissionNo,
      fullName: fullName,
      status: status ?? this.status,
      fullNameBn: fullNameBn,
      gender: gender,
      dob: dob,
      bloodGroup: bloodGroup,
      religion: religion,
      phone: phone,
      email: email,
      address: address,
      photoPath: photoPath,
      admissionDate: admissionDate,
      currentClassId: currentClassId ?? this.currentClassId,
      currentSectionId: currentSectionId ?? this.currentSectionId,
      previousSchool: previousSchool,
      className: className,
      sectionName: sectionName,
    );
  }
}

@immutable
class Guardian {
  const Guardian({
    required this.id,
    required this.fullName,
    this.relation,
    this.phone,
    this.altPhone,
    this.email,
    this.occupation,
    this.address,
    this.nationalId,
    this.isEmergency = false,
    this.linkedStudents = 0,
  });

  final int id;
  final String fullName;
  final String? relation;
  final String? phone;
  final String? altPhone;
  final String? email;
  final String? occupation;
  final String? address;
  final String? nationalId;
  final bool isEmergency;
  final int linkedStudents;

  factory Guardian.fromMap(Map<String, Object?> map) => Guardian(
        id: asInt(map['id']),
        fullName: asString(map['full_name']),
        relation: asStringOrNull(map['relation']),
        phone: asStringOrNull(map['phone']),
        altPhone: asStringOrNull(map['alt_phone']),
        email: asStringOrNull(map['email']),
        occupation: asStringOrNull(map['occupation']),
        address: asStringOrNull(map['address']),
        nationalId: asStringOrNull(map['national_id']),
        isEmergency: asBool(map['is_emergency']),
        linkedStudents: asInt(map['linked_students']),
      );
}

@immutable
class Employee {
  const Employee({
    required this.id,
    required this.employeeCode,
    required this.fullName,
    required this.designation,
    required this.type,
    required this.employmentStatus,
    this.department,
    this.joiningDate,
    this.phone,
    this.email,
    this.address,
    this.qualification,
    this.basicSalary = 0,
    this.gender,
    this.dob,
    this.photoPath,
    this.subjects = const <String>[],
    this.classTeacherOf,
  });

  final int id;
  final String employeeCode;
  final String fullName;
  final String designation;
  final String type;
  final String employmentStatus;
  final String? department;
  final DateTime? joiningDate;
  final String? phone;
  final String? email;
  final String? address;
  final String? qualification;
  final double basicSalary;
  final String? gender;
  final DateTime? dob;
  final String? photoPath;
  final List<String> subjects;
  final String? classTeacherOf;

  bool get isTeacher => type == 'teacher';
  bool get isActive => employmentStatus == 'active';

  String get initials => initialsOf(fullName);

  factory Employee.fromMap(Map<String, Object?> map) => Employee(
        id: asInt(map['id']),
        employeeCode: asString(map['employee_code']),
        fullName: asString(map['full_name']),
        designation: asString(map['designation']),
        type: asString(map['type'], 'teacher'),
        employmentStatus: asString(map['employment_status'], 'active'),
        department: asStringOrNull(map['department']),
        joiningDate: asDate(map['joining_date']),
        phone: asStringOrNull(map['phone']),
        email: asStringOrNull(map['email']),
        address: asStringOrNull(map['address']),
        qualification: asStringOrNull(map['qualification']),
        basicSalary: asDouble(map['basic_salary']),
        gender: asStringOrNull(map['gender']),
        dob: asDate(map['dob']),
        photoPath: asStringOrNull(map['photo_path']),
        subjects: asStringOrNull(map['subject_names'])?.split('|').where((s) => s.isNotEmpty).toList() ??
            const <String>[],
        classTeacherOf: asStringOrNull(map['class_teacher_of']),
      );
}

@immutable
class AdmissionApplication {
  const AdmissionApplication({
    required this.id,
    required this.applicationNo,
    required this.applicantName,
    required this.status,
    required this.appliedOn,
    this.gender,
    this.dob,
    this.guardianName,
    this.guardianPhone,
    this.guardianEmail,
    this.address,
    this.previousSchool,
    this.desiredClassId,
    this.desiredClassName,
    this.documents = const <String>[],
    this.decisionNote,
    this.decidedOn,
    this.studentId,
  });

  final int id;
  final String applicationNo;
  final String applicantName;
  final String status;
  final DateTime appliedOn;
  final String? gender;
  final DateTime? dob;
  final String? guardianName;
  final String? guardianPhone;
  final String? guardianEmail;
  final String? address;
  final String? previousSchool;
  final int? desiredClassId;
  final String? desiredClassName;
  final List<String> documents;
  final String? decisionNote;
  final DateTime? decidedOn;
  final int? studentId;

  bool get isPending => status == 'pending';
  bool get isConfirmed => status == 'confirmed';

  factory AdmissionApplication.fromMap(Map<String, Object?> map) => AdmissionApplication(
        id: asInt(map['id']),
        applicationNo: asString(map['application_no']),
        applicantName: asString(map['applicant_name']),
        status: asString(map['status'], 'pending'),
        appliedOn: asDate(map['applied_on']) ?? DateTime.now(),
        gender: asStringOrNull(map['gender']),
        dob: asDate(map['dob']),
        guardianName: asStringOrNull(map['guardian_name']),
        guardianPhone: asStringOrNull(map['guardian_phone']),
        guardianEmail: asStringOrNull(map['guardian_email']),
        address: asStringOrNull(map['address']),
        previousSchool: asStringOrNull(map['previous_school']),
        desiredClassId: asIntOrNull(map['desired_class_id']),
        desiredClassName: asStringOrNull(map['class_name']),
        documents: asStringOrNull(map['documents'])?.split(',').where((d) => d.trim().isNotEmpty).toList() ??
            const <String>[],
        decisionNote: asStringOrNull(map['decision_note']),
        decidedOn: asDate(map['decided_on']),
        studentId: asIntOrNull(map['student_id']),
      );
}

/// Lightweight reference used by pickers.
@immutable
class PersonRef {
  const PersonRef({required this.id, required this.label, this.sublabel});

  final int id;
  final String label;
  final String? sublabel;

  factory PersonRef.fromMap(Map<String, Object?> map) => PersonRef(
        id: asInt(map['id']),
        label: asString(map['label'] ?? map['full_name'] ?? map['name']),
        sublabel: asStringOrNull(map['sublabel']),
      );
}
