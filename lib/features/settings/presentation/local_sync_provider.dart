import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/edora_sync.dart';
import '../../../core/local_sync/local_sync.dart';
import '../../../core/providers.dart';
import '../../authentication/presentation/auth_providers.dart';

/// Encrypted sync with the school's other devices. Off until a person turns it on.
final localSyncProvider = Provider<LocalSync>((ref) {
  Timer? soon;
  final sync = edoraSync(
    ref.watch(databaseProvider),
    onApplied: () {
      soon ??= Timer(const Duration(milliseconds: 300), () {
        soon = null;
        bumpData(ref);
        ref.invalidate(usersProvider);
        ref.invalidate(rolesProvider);
        ref.invalidate(roleOptionsProvider);
        unawaited(ref.read(settingsProvider.notifier).reload());
        unawaited(ref.read(authControllerProvider.notifier).recheck());
      });
    },
  );
  ref.onDispose(() {
    soon?.cancel();
    sync.dispose();
  });
  unawaited(sync.start());
  return sync;
});
