import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/bootstrap.dart';
import 'core/providers.dart';
import 'core/services/bootstrap_scope.dart';
import 'features/authentication/presentation/auth_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final bootstrap = await AppBootstrap.run();

  runApp(
    ProviderScope(
      overrides: <Override>[
        databaseProvider.overrideWithValue(bootstrap.database),
        initialSettingsProvider.overrideWithValue(bootstrap.settings),
        initialAuthProvider.overrideWithValue(bootstrap.session),
        needsSetupProvider.overrideWith((ref) => bootstrap.needsSetup),
      ],
      child: const EdoraApp(),
    ),
  );
}
