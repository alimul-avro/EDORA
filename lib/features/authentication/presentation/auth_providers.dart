import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/security/password_hasher.dart';
import '../../../core/security/permissions.dart';
import '../data/auth_repository.dart';

/// Hash rounds used at runtime. Tests override this provider with a low value.
final passwordHashIterationsProvider = Provider<int>((ref) => PasswordHasher.defaultIterations);

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    ref.watch(databaseProvider),
    ref.watch(auditServiceProvider),
    ref.watch(settingsRepositoryProvider),
    hashIterations: ref.watch(passwordHashIterationsProvider),
  );
});

/// Session state. `null` means signed out.
class AuthController extends StateNotifier<AuthContext?> {
  AuthController(this._repository, AuthContext? initial) : super(initial);

  final AuthRepository _repository;

  Future<void> signIn({required String username, required String password}) async {
    state = await _repository.signIn(username: username, password: password);
  }

  /// Adopts a session created outside `signIn` (first-run wizard).
  void adopt(AuthContext actor) => state = actor;

  Future<void> signOut() async {
    final current = state;
    if (current != null) {
      await _repository.signOut(current);
    }
    state = null;
  }

  Future<void> refresh() async {
    final current = state;
    if (current == null) return;
    state = await _repository.reloadContext(current);
  }

  /// After another device changed accounts: takes over new rights, and signs out a person whose
  /// account was disabled or removed.
  Future<void> recheck() async {
    if (state == null) return;
    final now = await _repository.restoreSession();
    if (mounted && state != null) state = now;
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final current = state;
    if (current == null) return;
    await _repository.changePassword(
      current,
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
    state = current.copyWith(mustChangePassword: false);
  }
}

/// Overridden at bootstrap with the restored session (or null).
final initialAuthProvider = Provider<AuthContext?>((ref) => null);

final authControllerProvider = StateNotifierProvider<AuthController, AuthContext?>((ref) {
  return AuthController(ref.watch(authRepositoryProvider), ref.watch(initialAuthProvider));
});

/// Convenience for widgets: the signed-in actor, or null.
final currentUserProvider = Provider<AuthContext?>((ref) => ref.watch(authControllerProvider));

final usersProvider = FutureProvider.autoDispose((ref) async {
  return ref.watch(authRepositoryProvider).listUsers();
});

final rolesProvider = FutureProvider.autoDispose((ref) async {
  return ref.watch(authRepositoryProvider).listRoles();
});

final roleOptionsProvider = FutureProvider.autoDispose((ref) async {
  return ref.watch(authRepositoryProvider).roleOptions();
});

extension PermissionContextX on WidgetRef {
  bool can(String permission) {
    final actor = read(authControllerProvider);
    return actor != null && actor.can(permission);
  }
}
