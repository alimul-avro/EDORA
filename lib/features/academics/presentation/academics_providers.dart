import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../shared/models/academic.dart';
import '../../../shared/models/examination.dart';
import '../../../shared/models/people.dart';
import '../data/academics_repository.dart';

final academicsRepositoryProvider = Provider<AcademicsRepository>(
  (ref) => AcademicsRepository(ref.watch(databaseProvider), ref.watch(auditServiceProvider)),
);

final sessionsProvider = FutureProvider.autoDispose<List<AcademicSession>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(academicsRepositoryProvider).sessions();
});

final currentSessionProvider = FutureProvider<AcademicSession?>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(academicsRepositoryProvider).currentSession();
});

final classesProvider = FutureProvider.autoDispose<List<SchoolClass>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(academicsRepositoryProvider).classes();
});

final sectionsProvider = FutureProvider.autoDispose<List<Section>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(academicsRepositoryProvider).sections();
});

final subjectsProvider = FutureProvider.autoDispose<List<Subject>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(academicsRepositoryProvider).subjects();
});

final classOptionsProvider = FutureProvider.autoDispose<List<LookupOption>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(academicsRepositoryProvider).classOptions();
});

final sectionOptionsProvider = FutureProvider.autoDispose<List<LookupOption>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(academicsRepositoryProvider).sectionOptions();
});

final gradingSystemsProvider = FutureProvider.autoDispose<List<GradingSystem>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(academicsRepositoryProvider).gradingSystems();
});

final examTypesProvider = FutureProvider.autoDispose<List<ExamType>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(academicsRepositoryProvider).examTypes();
});

final enrollmentProvider = FutureProvider.autoDispose<List<Enrollment>>((ref) {
  ref.watch(dataRevisionProvider);
  final session = ref.watch(currentSessionProvider).valueOrNull;
  return ref.watch(academicsRepositoryProvider).enrollments(sessionId: session?.id);
});

final studentRefsProvider = FutureProvider.autoDispose.family<List<PersonRef>, String>((ref, search) {
  ref.watch(dataRevisionProvider);
  return ref.watch(academicsRepositoryProvider).studentRefs(search: search);
});
