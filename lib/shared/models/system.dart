import 'package:flutter/foundation.dart';

import 'map_utils.dart';

@immutable
class RoleRecord {
  const RoleRecord({
    required this.id,
    required this.code,
    required this.name,
    required this.permissions,
    this.description,
    this.isSystem = false,
    this.userCount = 0,
  });

  final int id;
  final String code;
  final String name;
  final List<String> permissions;
  final String? description;
  final bool isSystem;
  final int userCount;

  factory RoleRecord.fromMap(Map<String, Object?> map) => RoleRecord(
        id: asInt(map['id']),
        code: asString(map['code']),
        name: asString(map['name']),
        permissions:
            asStringOrNull(map['permissions'])?.replaceAll(RegExp(r'[\[\]"]'), '').split(',').where((p) => p.isNotEmpty).toList() ??
                const <String>[],
        description: asStringOrNull(map['description']),
        isSystem: asBool(map['is_system']),
        userCount: asInt(map['user_count']),
      );
}

@immutable
class UserRecord {
  const UserRecord({
    required this.id,
    required this.username,
    required this.fullName,
    required this.roleId,
    required this.roleName,
    required this.isActive,
    this.email,
    this.phone,
    this.lastLoginAt,
    this.mustChangePassword = false,
  });

  final int id;
  final String username;
  final String fullName;
  final int roleId;
  final String roleName;
  final bool isActive;
  final String? email;
  final String? phone;
  final DateTime? lastLoginAt;
  final bool mustChangePassword;

  factory UserRecord.fromMap(Map<String, Object?> map) => UserRecord(
        id: asInt(map['id']),
        username: asString(map['username']),
        fullName: asString(map['full_name']),
        roleId: asInt(map['role_id']),
        roleName: asString(map['role_name']),
        isActive: asBool(map['is_active'], fallback: true),
        email: asStringOrNull(map['email']),
        phone: asStringOrNull(map['phone']),
        lastLoginAt: asDateTime(map['last_login_at']),
        mustChangePassword: asBool(map['must_change_password']),
      );
}

@immutable
class AuditEntry {
  const AuditEntry({
    required this.id,
    required this.action,
    required this.entity,
    required this.createdAt,
    this.username,
    this.entityId,
    this.details,
  });

  final int id;
  final String action;
  final String entity;
  final DateTime createdAt;
  final String? username;
  final String? entityId;
  final String? details;

  factory AuditEntry.fromMap(Map<String, Object?> map) => AuditEntry(
        id: asInt(map['id']),
        action: asString(map['action']),
        entity: asString(map['entity']),
        createdAt: asDateTime(map['created_at']) ?? DateTime.now(),
        username: asStringOrNull(map['username']),
        entityId: asStringOrNull(map['entity_id']),
        details: asStringOrNull(map['details']),
      );
}

@immutable
class Notice {
  const Notice({
    required this.id,
    required this.title,
    required this.body,
    required this.category,
    required this.audience,
    required this.publishDate,
    this.expiryDate,
    this.isPinned = false,
    this.createdAt,
    this.createdBy,
  });

  final int id;
  final String title;
  final String body;
  final String category;
  final String audience;
  final DateTime publishDate;
  final DateTime? expiryDate;
  final bool isPinned;
  final DateTime? createdAt;
  final String? createdBy;

  bool get isExpired => expiryDate != null && expiryDate!.isBefore(DateTime.now());

  bool get isPublished => !publishDate.isAfter(DateTime.now());

  factory Notice.fromMap(Map<String, Object?> map) => Notice(
        id: asInt(map['id']),
        title: asString(map['title']),
        body: asString(map['body']),
        category: asString(map['category'], 'general'),
        audience: asString(map['audience'], 'all'),
        publishDate: asDate(map['publish_date']) ?? DateTime.now(),
        expiryDate: asDate(map['expiry_date']),
        isPinned: asBool(map['is_pinned']),
        createdAt: asDateTime(map['created_at']),
        createdBy: asStringOrNull(map['created_by_name']),
      );
}

@immutable
class BackupRecord {
  const BackupRecord({
    required this.id,
    required this.fileName,
    required this.filePath,
    required this.sizeBytes,
    required this.checksum,
    required this.schemaVersion,
    required this.appVersion,
    required this.createdAt,
    this.recordCounts = const <String, int>{},
    this.note,
  });

  final int id;
  final String fileName;
  final String filePath;
  final int sizeBytes;
  final String checksum;
  final int schemaVersion;
  final String appVersion;
  final DateTime createdAt;
  final Map<String, int> recordCounts;
  final String? note;

  factory BackupRecord.fromMap(Map<String, Object?> map) => BackupRecord(
        id: asInt(map['id']),
        fileName: asString(map['file_name']),
        filePath: asString(map['file_path']),
        sizeBytes: asInt(map['size_bytes']),
        checksum: asString(map['checksum']),
        schemaVersion: asInt(map['schema_version']),
        appVersion: asString(map['app_version']),
        createdAt: asDateTime(map['created_at']) ?? DateTime.now(),
        recordCounts: parseCountJson(map['record_counts']),
        note: asStringOrNull(map['note']),
      );
}

/// Parses `{"students":3}` into a map without importing dart:convert everywhere.
Map<String, int> parseCountJson(Object? raw) {
  final text = asStringOrNull(raw);
  if (text == null || !text.startsWith('{')) return const <String, int>{};
  final body = text.substring(1, text.length - 1);
  if (body.trim().isEmpty) return const <String, int>{};
  final result = <String, int>{};
  for (final pair in body.split(',')) {
    final idx = pair.indexOf(':');
    if (idx == -1) continue;
    final key = pair.substring(0, idx).replaceAll('"', '').trim();
    final value = int.tryParse(pair.substring(idx + 1).replaceAll('"', '').trim());
    if (key.isNotEmpty && value != null) result[key] = value;
  }
  return result;
}

@immutable
class RoleOption {
  const RoleOption({required this.id, required this.name, required this.code});

  final int id;
  final String name;
  final String code;
}
