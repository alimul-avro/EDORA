import 'dart:convert';

import 'package:sqflite_common/sqlite_api.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/seed.dart';
import '../../../core/security/password_hasher.dart';
import '../../../core/security/permissions.dart';
import '../../../core/services/audit_service.dart';
import '../../../core/services/settings_service.dart';
import '../../../core/utils/app_exceptions.dart';
import '../../../core/utils/folders.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/map_utils.dart';
import '../../../shared/models/system.dart';

/// Draft for creating/updating a user account.
class UserDraft {
  const UserDraft({
    required this.username,
    required this.fullName,
    required this.roleId,
    this.email,
    this.phone,
    this.password,
    this.isActive = true,
  });

  final String username;
  final String fullName;
  final int roleId;
  final String? email;
  final String? phone;
  final String? password;
  final bool isActive;
}

class AuthRepository {
  AuthRepository(
    this._db,
    this._audit,
    this._settings, {
    this.hashIterations = PasswordHasher.defaultIterations,
  });

  final AppDatabase _db;
  final AuditService _audit;
  final SettingsRepository _settings;

  /// Lowered in tests so the suite stays fast; production uses 120k rounds.
  final int hashIterations;

  Future<bool> get needsSetup async => await _db.count('SELECT COUNT(*) FROM users') == 0;

  Future<AuthContext> signIn({required String username, required String password}) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT u.*, r.code AS role_code, r.name AS role_name, r.permissions AS role_permissions
      FROM users u JOIN roles r ON r.id = u.role_id
      WHERE lower(u.username) = ?
      ''',
      <Object?>[username.trim().toLowerCase()],
    );
    if (rows.isEmpty) {
      await _audit.log(_db.db, actor: null, action: 'login_failed', entity: 'user', details: username);
      throw const AuthException('error.loginFailed');
    }
    final row = rows.first;
    if (!asBool(row['is_active'], fallback: true)) {
      throw const AuthException('error.accountInactive');
    }
    final stored = PasswordHash(
      hash: asString(row['password_hash']),
      salt: asString(row['password_salt']),
      iterations: asInt(row['hash_iterations'], PasswordHasher.defaultIterations),
    );
    if (!PasswordHasher.verify(password, stored)) {
      await _audit.log(_db.db, actor: null, action: 'login_failed', entity: 'user', entityId: row['id']);
      throw const AuthException('error.loginFailed');
    }
    final context = _contextFromRow(row);
    await _db.transaction((txn) async {
      await txn.update(
        'users',
        <String, Object?>{'last_login_at': nowStamp()},
        where: 'id = ?',
        whereArgs: <Object?>[context.userId],
      );
      await _settings.put(txn, SettingKeys.currentUserId, '${context.userId}');
      await _audit.log(txn, actor: context, action: 'login', entity: 'user', entityId: context.userId);
    });
    return context;
  }

  /// Restores a session after restart. Returns null when the user was disabled
  /// or deleted since the last sign-in.
  Future<AuthContext?> restoreSession() async {
    final raw = await _settings.read(SettingKeys.currentUserId);
    final userId = int.tryParse(raw ?? '');
    if (userId == null) return null;
    final rows = await _db.db.rawQuery(
      '''
      SELECT u.*, r.code AS role_code, r.name AS role_name, r.permissions AS role_permissions
      FROM users u JOIN roles r ON r.id = u.role_id
      WHERE u.id = ? AND u.is_active = 1
      ''',
      <Object?>[userId],
    );
    if (rows.isEmpty) return null;
    return _contextFromRow(rows.first);
  }

  Future<void> signOut(AuthContext actor) async {
    await _db.transaction((txn) async {
      await _settings.clear(txn, SettingKeys.currentUserId);
      await _audit.log(txn, actor: actor, action: 'logout', entity: 'user', entityId: actor.userId);
    });
  }

  Future<AuthContext> reloadContext(AuthContext actor) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT u.*, r.code AS role_code, r.name AS role_name, r.permissions AS role_permissions
      FROM users u JOIN roles r ON r.id = u.role_id WHERE u.id = ?
      ''',
      <Object?>[actor.userId],
    );
    if (rows.isEmpty) throw const AuthException('error.loginFailed');
    return _contextFromRow(rows.first);
  }

  Future<void> changePassword(
    AuthContext actor, {
    required String currentPassword,
    required String newPassword,
    int? targetUserId,
  }) async {
    final userId = targetUserId ?? actor.userId;
    if (userId != actor.userId) actor.require(Perm.usersManage);
    if (userId == actor.userId) {
      final rows = await _db.db.query('users', where: 'id = ?', whereArgs: <Object?>[userId]);
      if (rows.isEmpty) throw const NotFoundException();
      final stored = PasswordHash(
        hash: asString(rows.first['password_hash']),
        salt: asString(rows.first['password_salt']),
        iterations: asInt(rows.first['hash_iterations'], PasswordHasher.defaultIterations),
      );
      if (!PasswordHasher.verify(currentPassword, stored)) {
        throw const AuthException('error.loginFailed');
      }
    }
    _validatePassword(newPassword);
    final hash = PasswordHasher.create(newPassword, iterations: hashIterations);
    await _db.transaction((txn) async {
      await txn.update(
        'users',
        <String, Object?>{
          'password_hash': hash.hash,
          'password_salt': hash.salt,
          'hash_iterations': hash.iterations,
          'must_change_password': 0,
          'updated_at': nowStamp(),
        },
        where: 'id = ?',
        whereArgs: <Object?>[userId],
      );
      await _audit.log(txn, actor: actor, action: 'password_changed', entity: 'user', entityId: userId);
    });
  }

  void _validatePassword(String password) {
    if (password.length < 8 || !RegExp(r'[A-Za-z]').hasMatch(password) || !RegExp(r'\d').hasMatch(password)) {
      throw const ValidationException(ValidationMsgs.passwordTooShort);
    }
  }

  /// First-run wizard: creates the administrator, stores school identity and
  /// opens the first academic session.
  Future<AuthContext> completeFirstRun({
    required String username,
    required String password,
    required String fullName,
    required String schoolName,
    String? schoolNameBn,
    String? schoolAddress,
    String? schoolPhone,
    String? schoolEmail,
    String? principalName,
  }) async {
    if (await _db.count('SELECT COUNT(*) FROM users') > 0) {
      throw const ConflictException('validation.duplicate', detail: 'administrator already exists');
    }
    _validatePassword(password);
    if (username.trim().length < 3) throw const ValidationException(ValidationMsgs.range);
    final hash = PasswordHasher.create(password, iterations: hashIterations);
    final stamp = nowStamp();

    final userId = await _db.transaction((txn) async {
      final roleRows = await txn.query('roles', columns: <String>['id'], where: 'code = ?', whereArgs: <Object?>['administrator']);
      if (roleRows.isEmpty) throw const AppDatabaseException('error.database', detail: 'administrator role missing');
      final roleId = asInt(roleRows.first['id']);
      final id = await txn.insert('users', <String, Object?>{
        'username': username.trim(),
        'password_hash': hash.hash,
        'password_salt': hash.salt,
        'hash_iterations': hash.iterations,
        'full_name': fullName.trim(),
        'email': schoolEmail,
        'role_id': roleId,
        'must_change_password': 0,
        'is_active': 1,
        'created_at': stamp,
        'updated_at': stamp,
      });
      await SeedData.createFirstSession(txn);
      await _audit.log(txn, actor: null, action: 'first_run', entity: 'user', entityId: id);
      return id;
    });

    final settings = (await _settings.load()).copyWith(
      schoolName: schoolName.trim(),
      schoolNameBn: (schoolNameBn ?? '').trim(),
      schoolAddress: (schoolAddress ?? '').trim(),
      schoolPhone: (schoolPhone ?? '').trim(),
      schoolEmail: (schoolEmail ?? '').trim(),
      principalName: (principalName ?? '').trim(),
      setupCompleted: true,
    );
    await _settings.save(settings);
    await _settings.writeValue(SettingKeys.currentUserId, '$userId');

    final rows = await _db.db.rawQuery(
      '''
      SELECT u.*, r.code AS role_code, r.name AS role_name, r.permissions AS role_permissions
      FROM users u JOIN roles r ON r.id = u.role_id WHERE u.id = ?
      ''',
      <Object?>[userId],
    );
    return _contextFromRow(rows.first);
  }

  Future<List<UserRecord>> listUsers() async {
    final rows = await _db.db.rawQuery('''
      SELECT u.*, r.name AS role_name FROM users u
      JOIN roles r ON r.id = u.role_id
      ORDER BY u.is_active DESC, u.full_name COLLATE NOCASE
    ''');
    return rows.map(UserRecord.fromMap).toList(growable: false);
  }

  Future<List<RoleRecord>> listRoles() async {
    final rows = await _db.db.rawQuery('''
      SELECT r.*, (SELECT COUNT(*) FROM users u WHERE u.role_id = r.id) AS user_count
      FROM roles r ORDER BY r.is_system DESC, r.name COLLATE NOCASE
    ''');
    return rows.map(RoleRecord.fromMap).toList(growable: false);
  }

  Future<List<RoleOption>> roleOptions() async =>
      (await listRoles()).map((r) => RoleOption(id: r.id, name: r.name, code: r.code)).toList(growable: false);

  Future<int> createUser(AuthContext actor, UserDraft draft) async {
    actor.require(Perm.usersManage);
    final username = draft.username.trim();
    if (username.length < 3) throw const ValidationException(ValidationMsgs.range);
    final password = draft.password ?? '';
    _validatePassword(password);
    final hash = PasswordHasher.create(password, iterations: hashIterations);
    final stamp = nowStamp();
    try {
      return await _db.transaction((txn) async {
        final existing = await txn.query('users', columns: <String>['id'], where: 'lower(username) = ?', whereArgs: <Object?>[username.toLowerCase()]);
        if (existing.isNotEmpty) throw const ConflictException('validation.duplicate');
        final id = await txn.insert('users', <String, Object?>{
          'username': username,
          'password_hash': hash.hash,
          'password_salt': hash.salt,
          'hash_iterations': hash.iterations,
          'full_name': draft.fullName.trim(),
          'email': draft.email,
          'phone': draft.phone,
          'role_id': draft.roleId,
          'must_change_password': 1,
          'is_active': draft.isActive ? 1 : 0,
          'created_at': stamp,
          'updated_at': stamp,
        });
        await _audit.log(txn, actor: actor, action: 'user_created', entity: 'user', entityId: id, details: username);
        return id;
      });
    } on DatabaseException catch (error) {
      if ('$error'.contains('UNIQUE')) throw const ConflictException('validation.duplicate');
      rethrow;
    }
  }

  Future<void> updateUser(AuthContext actor, int userId, UserDraft draft, {bool keepPassword = true}) async {
    actor.require(Perm.usersManage);
    if (userId == actor.userId && !draft.isActive) {
      throw const ValidationException('validation.range', detail: 'cannot disable your own account');
    }
    await _db.transaction((txn) async {
      final values = <String, Object?>{
        'username': draft.username.trim(),
        'full_name': draft.fullName.trim(),
        'email': draft.email,
        'phone': draft.phone,
        'role_id': draft.roleId,
        'is_active': draft.isActive ? 1 : 0,
        'updated_at': nowStamp(),
      };
      if (!keepPassword && (draft.password?.isNotEmpty ?? false)) {
        _validatePassword(draft.password!);
        final hash = PasswordHasher.create(draft.password!, iterations: hashIterations);
        values['password_hash'] = hash.hash;
        values['password_salt'] = hash.salt;
        values['hash_iterations'] = hash.iterations;
        values['must_change_password'] = 1;
      }
      await txn.update('users', values, where: 'id = ?', whereArgs: <Object?>[userId]);
      await _audit.log(txn, actor: actor, action: 'user_updated', entity: 'user', entityId: userId);
    });
  }

  Future<void> setUserActive(AuthContext actor, int userId, bool active) async {
    actor.require(Perm.usersManage);
    if (userId == actor.userId && !active) {
      throw const ValidationException('validation.range', detail: 'cannot disable your own account');
    }
    await _db.transaction((txn) async {
      await txn.update(
        'users',
        <String, Object?>{'is_active': active ? 1 : 0, 'updated_at': nowStamp()},
        where: 'id = ?',
        whereArgs: <Object?>[userId],
      );
      await _audit.log(
        txn,
        actor: actor,
        action: active ? 'user_enabled' : 'user_disabled',
        entity: 'user',
        entityId: userId,
      );
    });
  }

  Future<int> saveRole(
    AuthContext actor, {
    int? id,
    required String code,
    required String name,
    String? description,
    required List<String> permissions,
  }) async {
    actor.require(Perm.usersManage);
    final stamp = nowStamp();
    return _db.transaction((txn) async {
      if (id == null) {
        final newId = await txn.insert('roles', <String, Object?>{
          'code': code.trim().toLowerCase().replaceAll(' ', '_'),
          'name': name.trim(),
          'description': description,
          'permissions': jsonEncode(permissions),
          'is_system': 0,
          'created_at': stamp,
        });
        await _audit.log(txn, actor: actor, action: 'role_created', entity: 'role', entityId: newId);
        return newId;
      }
      await txn.update(
        'roles',
        <String, Object?>{
          'name': name.trim(),
          'description': description,
          'permissions': jsonEncode(permissions),
        },
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
      await _audit.log(txn, actor: actor, action: 'role_updated', entity: 'role', entityId: id);
      return id;
    });
  }

  Future<void> deleteRole(AuthContext actor, int roleId) async {
    actor.require(Perm.usersManage);
    final role = await _db.db.query('roles', where: 'id = ?', whereArgs: <Object?>[roleId]);
    if (role.isEmpty) throw const NotFoundException();
    if (asBool(role.first['is_system'])) {
      throw const ConflictException('error.deleteBlocked', detail: 'system roles cannot be removed');
    }
    final users = await _db.count('SELECT COUNT(*) FROM users WHERE role_id = ?', <Object?>[roleId]);
    if (users > 0) throw const ConflictException('error.deleteBlocked');
    await _db.transaction((txn) async {
      await txn.delete('roles', where: 'id = ?', whereArgs: <Object?>[roleId]);
      await _audit.log(txn, actor: actor, action: 'role_deleted', entity: 'role', entityId: roleId);
    });
  }

  static AuthContext _contextFromRow(Map<String, Object?> row) {
    final rawPermissions = asString(row['role_permissions'], '[]');
    List<String> permissions;
    try {
      permissions = (jsonDecode(rawPermissions) as List<dynamic>).map((e) => '$e').toList();
    } on Object {
      permissions = const <String>[];
    }
    return AuthContext(
      userId: asInt(row['id']),
      username: asString(row['username']),
      fullName: asString(row['full_name']),
      roleId: asInt(row['role_id']),
      roleCode: asString(row['role_code']),
      roleName: asString(row['role_name']),
      permissions: permissions,
      email: asStringOrNull(row['email']),
      phone: asStringOrNull(row['phone']),
      mustChangePassword: asBool(row['must_change_password']),
    );
  }

  /// Renders a user's role label for the audit log export.
  static String describeRole(RoleRecord role) => '${role.name} (${Formatters.toAsciiDigits(role.code)})';
}

/// Local-only security note surfaced in the UI and docs.
const String kLocalSecurityNotice =
    'EDORA stores data in a local SQLite database protected by OS file permissions. '
    'It is not encrypted at rest — use full-disk encryption and OS accounts on shared machines.';
