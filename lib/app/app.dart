import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_constants.dart';
import '../core/localization/app_localizations.dart';
import '../core/providers.dart';
import '../core/router/app_router.dart';
import '../core/services/github_update_service.dart';
import '../core/theme/edora_theme.dart';
import '../core/utils/formatters.dart';

/// Root widget: theme, locale, formatters and router in one place. Both theme
/// and language come from persisted settings, so a restart restores them.
class EdoraApp extends ConsumerWidget {
  const EdoraApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final router = ref.watch(routerProvider);

    return FormattersScope(
      formatters: settings.formatters,
      child: MaterialApp.router(
        title: 'EDORA — School Management System',
        debugShowCheckedModeBanner: false,
        theme: EdoraTheme.light(bangla: settings.isBangla),
        darkTheme: EdoraTheme.dark(bangla: settings.isBangla),
        themeMode: settings.themeMode,
        locale: settings.locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        routerConfig: router,
        builder: (context, child) => MediaQuery.withClampedTextScaling(
          minScaleFactor: 0.9,
          maxScaleFactor: 1.3,
          child: AutoUpdateGate(
            repoName: 'EDORA',
            currentVersion: AppInfo.version,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}
