import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Lets the open screen ask before something that was not saved is dropped. The router asks it
/// for every way out: the menu, a link, and the Back key.
class LeaveGuard {
  Future<bool> Function()? _ask;

  void hold(Future<bool> Function() ask) => _ask = ask;

  /// Does nothing when another screen took over already.
  void release(Future<bool> Function() ask) {
    if (_ask == ask) _ask = null;
  }

  FutureOr<bool> mayLeave() => _ask?.call() ?? true;
}

final leaveGuardProvider = Provider<LeaveGuard>((ref) => LeaveGuard());
