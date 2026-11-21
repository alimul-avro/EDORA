import 'package:sqflite_common/sqlite_api.dart';

import '../constants/app_constants.dart';
import 'schema.dart';

/// Applies ordered schema steps. Each step runs inside the transaction opened by
/// SQLite's `onCreate`/`onUpgrade` callback, so a failed migration rolls back.
abstract final class AppMigrations {
  static int get currentVersion => AppInfo.schemaVersion;

  static final Map<int, Future<void> Function(DatabaseExecutor db)> _steps =
      <int, Future<void> Function(DatabaseExecutor db)>{
    1: _v1,
    2: _v2,
  };

  static Future<void> _run(DatabaseExecutor db, List<String> statements) async {
    for (final statement in statements) {
      await db.execute(statement);
    }
  }

  static Future<void> _v1(DatabaseExecutor db) => _run(db, SchemaSql.v1);

  static Future<void> _v2(DatabaseExecutor db) => _run(db, SchemaSql.v2);

  /// Upgrades from [fromVersion] (0 for a fresh database) to [toVersion].
  static Future<void> migrate(
    DatabaseExecutor db, {
    required int fromVersion,
    required int toVersion,
  }) async {
    if (fromVersion > toVersion) {
      throw StateError('Database schema $fromVersion is newer than expected $toVersion');
    }
    for (var version = fromVersion + 1; version <= toVersion; version++) {
      final step = _steps[version];
      if (step == null) {
        throw StateError('Missing migration step for schema version $version');
      }
      await step(db);
    }
  }

  static Future<void> onCreate(Database db, int version) async {
    await migrate(db, fromVersion: 0, toVersion: version);
  }

  static Future<void> onUpgrade(Database db, int oldVersion, int newVersion) async {
    await migrate(db, fromVersion: oldVersion, toVersion: newVersion);
  }
}
