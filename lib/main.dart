import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/bootstrap.dart';
import 'core/local_sync/sync_background.dart';
import 'core/providers.dart';
import 'core/services/app_updater.dart';
import 'core/services/bootstrap_scope.dart';
import 'features/authentication/presentation/auth_providers.dart';
import 'features/settings/presentation/local_sync_provider.dart';

/// Android starts it with `--background` after a restart of the phone, when only local sync
/// is needed. Then the screens wait for a window.
Future<void> main(List<String> arguments) async {
  WidgetsFlutterBinding.ensureInitialized();
  // Listens from the start, because the window can come while the database opens.
  final window = arguments.contains('--background') ? firstWindow() : null;
  final bootstrap = await AppBootstrap.run();
  final container = ProviderContainer(
    overrides: <Override>[
      databaseProvider.overrideWithValue(bootstrap.database),
      initialSettingsProvider.overrideWithValue(bootstrap.settings),
      initialAuthProvider.overrideWithValue(bootstrap.session),
      needsSetupProvider.overrideWith((ref) => bootstrap.needsSetup),
    ],
  );
  if (window != null) {
    container.read(localSyncProvider);
    await window;
  }
  _updateInTray();

  runApp(
    UncontrolledProviderScope(container: container, child: const EdoraApp()),
  );
}

/// An update also installs by itself while the window is closed and sync goes on in the tray.
void _updateInTray() {
  final updater = AppUpdater.instance, background = SyncBackground.instance;
  Future<void> look() async {
    if (updater.step == UpdateStep.ready && await background.isHidden()) {
      await updater.installHidden();
    }
  }

  updater.addListener(look);
  background.onHidden = look;
}
