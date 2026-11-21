import 'dart:io';

import 'package:intl/date_symbol_data_local.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/constants/app_constants.dart';
import '../core/database/app_database.dart';
import '../core/database/seed.dart';
import '../core/security/permissions.dart';
import '../core/services/audit_service.dart';
import '../core/services/settings_service.dart';
import '../features/authentication/data/auth_repository.dart';

/// Everything resolved before the first frame: the database, the saved settings
/// and the restored session.
class AppBootstrap {
  const AppBootstrap({
    required this.database,
    required this.settings,
    required this.session,
    required this.needsSetup,
    required this.dataDirectory,
  });

  final AppDatabase database;
  final AppSettings settings;
  final AuthContext? session;
  final bool needsSetup;
  final String dataDirectory;

  static Future<AppBootstrap> run() async {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      AppDatabase.initFfi();
    }
    final directory = await getApplicationSupportDirectory();
    final dataDir = directory.path;
    await Directory(p.join(dataDir, 'attachments')).create(recursive: true);

    final database = await AppDatabase.open(path: p.join(dataDir, AppInfo.databaseFileName));
    await SeedData.ensure(database.db);

    final settingsRepository = SettingsRepository(database);
    final settings = await settingsRepository.load();
    final audit = AuditService(database);
    final auth = AuthRepository(database, audit, settingsRepository);
    final needsSetup = await auth.needsSetup;
    final session = needsSetup ? null : await auth.restoreSession();

    await initializeDateFormatting('en');
    await initializeDateFormatting('bn');

    return AppBootstrap(
      database: database,
      settings: settings,
      session: session,
      needsSetup: needsSetup,
      dataDirectory: dataDir,
    );
  }
}
