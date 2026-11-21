import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' as mobile;
import 'package:sqflite_common/sqlite_api.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../utils/app_exceptions.dart';
import 'migrations.dart';

/// Thin wrapper around a SQLite connection shared by every repository.
///
/// Android uses the platform `sqflite` implementation; Windows/Linux/macOS and
/// the test suite use `sqflite_common_ffi`. The schema is identical on both.
class AppDatabase {
  AppDatabase._(this.db, this.path);

  final Database db;
  final String path;

  static bool _ffiInitialised = false;

  static void initFfi() {
    if (_ffiInitialised) return;
    sqfliteFfiInit();
    _ffiInitialised = true;
  }

  /// Opens (and migrates) the database. Pass [inMemory] for tests.
  static Future<AppDatabase> open({
    String? path,
    bool inMemory = false,
    DatabaseFactory? factory,
    int? version,
  }) async {
    final DatabaseFactory effectiveFactory = factory ?? _defaultFactory();
    final databasePath = inMemory ? inMemoryDatabasePath : path;
    if (!inMemory && (databasePath == null || databasePath.isEmpty)) {
      throw const AppDatabaseException('error.database', detail: 'database path was not resolved');
    }
    try {
      final database = await effectiveFactory.openDatabase(
        databasePath!,
        options: OpenDatabaseOptions(
          version: version ?? AppMigrations.currentVersion,
          onConfigure: _onConfigure,
          onCreate: AppMigrations.onCreate,
          onUpgrade: AppMigrations.onUpgrade,
          onDowngrade: _onDowngrade,
        ),
      );
      return AppDatabase._(database, databasePath);
    } on Object catch (error) {
      throw AppDatabaseException('error.database', detail: '$error');
    }
  }

  static DatabaseFactory _defaultFactory() {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      initFfi();
      return databaseFactoryFfi;
    }
    return mobile.databaseFactory;
  }

  /// Refuses to open a database created by a newer application build instead
  /// of deleting the user's data.
  static Future<void> _onDowngrade(Database db, int oldVersion, int newVersion) async {
    throw StateError(
      'Database schema $oldVersion is newer than this build supports ($newVersion). '
      'Please install the newer EDORA version instead of overwriting the file.',
    );
  }

  static Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
    try {
      await db.execute('PRAGMA journal_mode = WAL');
    } on Object {
      // In-memory databases and some filesystems reject WAL; not fatal.
    }
    await db.execute('PRAGMA synchronous = NORMAL');
  }

  Future<T> transaction<T>(Future<T> Function(Transaction txn) action) => db.transaction(action);

  Future<List<Map<String, Object?>>> raw(String sql, [List<Object?>? args]) =>
      db.rawQuery(sql, args);

  Future<int> count(String sql, [List<Object?>? args]) async {
    final rows = await db.rawQuery(sql, args);
    if (rows.isEmpty) return 0;
    final value = rows.first.values.first;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse('$value') ?? 0;
  }

  Future<void> close() => db.close();

  /// Absolute path of an attachment file stored relative to the database folder.
  String resolveAttachment(String relativePath) =>
      p.isAbsolute(relativePath) ? relativePath : p.join(p.dirname(path), relativePath);

  Future<bool> integrityCheck() async {
    final rows = await db.rawQuery('PRAGMA integrity_check');
    if (rows.isEmpty) return false;
    return '${rows.first.values.first}'.toLowerCase() == 'ok';
  }

  /// Row counts used by backup manifests and the settings screen.
  Future<Map<String, int>> tableCounts(List<String> tables) async {
    final result = <String, int>{};
    for (final table in tables) {
      try {
        result[table] = await count('SELECT COUNT(*) FROM $table');
      } on Object {
        result[table] = -1;
      }
    }
    return result;
  }
}

/// Raw SQL helper for repositories: builds `?, ?, ?` placeholders.
String placeholders(int count) => List<String>.filled(count, '?').join(', ');
