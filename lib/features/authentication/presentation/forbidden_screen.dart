import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/router/app_router.dart';
import '../../../shared/widgets/primitives.dart';
import 'auth_providers.dart';

class ForbiddenScreen extends ConsumerWidget {
  const ForbiddenScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actor = ref.watch(authControllerProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('error.forbidden'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: EmptyState(
            icon: Icons.lock_outline,
            title: context.tr('error.permissionDenied'),
            message: '${actor?.roleName ?? ''}',
            action: EdoraPrimaryButton(
              label: context.tr('nav.dashboard'),
              icon: Icons.dashboard_outlined,
              onPressed: () => context.go(AppRoutes.dashboard),
            ),
          ),
        ),
      ),
    );
  }
}
