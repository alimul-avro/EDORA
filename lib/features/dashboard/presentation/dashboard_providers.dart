import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/repositories.dart';
import '../../../shared/models/dashboard.dart';
import '../../academics/presentation/academics_providers.dart';

final dashboardDataProvider = FutureProvider.autoDispose<DashboardData>((ref) async {
  ref.watch(dataRevisionProvider);
  final session = await ref.watch(currentSessionProvider.future);
  return ref.watch(dashboardRepositoryProvider).load(
        sessionId: session?.id,
        sessionName: session?.name,
      );
});
