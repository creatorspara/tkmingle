import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/models/circle_event_model.dart';
import '../data/models/club_head_request_model.dart';
import '../data/repositories/circle_events_repository.dart';
import 'auth_provider.dart';

final circleEventsRepositoryProvider = Provider<CircleEventsRepository>((ref) {
  return LocalCircleEventsRepository();
});

final circleEventsListProvider =
    FutureProvider.family<List<CircleEventModel>, String>(
        (ref, circleId) async {
  final repo = ref.watch(circleEventsRepositoryProvider);
  return repo.getEventsForCircle(circleId);
});

final userJoinedEventsProvider =
    FutureProvider<List<CircleEventModel>>((ref) async {
  final repo = ref.watch(circleEventsRepositoryProvider);
  final user = ref.watch(authProvider).value;
  if (user == null) return [];
  return repo.getMyJoinedEvents(user.uid);
});

final eventByCodeProvider =
    FutureProvider.family<CircleEventModel?, String>((ref, code) async {
  if (code.trim().isEmpty) return null;
  final repo = ref.watch(circleEventsRepositoryProvider);
  return repo.getEventByCode(code);
});

final isClubHeadProvider =
    FutureProvider.family<bool, String>((ref, circleId) async {
  final repo = ref.watch(circleEventsRepositoryProvider);
  final user = ref.watch(authProvider).value;
  if (user == null) return false;
  if (user.isAdmin) return true;
  return repo.isUserClubHead(circleId, user.uid);
});

final pendingClubHeadRequestsProvider =
    FutureProvider<List<ClubHeadRequestModel>>((ref) async {
  final repo = ref.watch(circleEventsRepositoryProvider);
  return repo.getPendingClubHeadRequests();
});
