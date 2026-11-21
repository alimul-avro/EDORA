import 'package:flutter_riverpod/flutter_riverpod.dart';

/// True on a brand-new install with no user accounts. Overridden at bootstrap and
/// flipped to false once the first-run wizard has created the administrator.
final needsSetupProvider = StateProvider<bool>((ref) => false);
