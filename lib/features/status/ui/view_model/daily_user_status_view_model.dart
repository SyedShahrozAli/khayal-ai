import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../model/daily_user_status.dart';
import '../../repository/daily_user_status_repository.dart';

final dailyUserStatusViewModelProvider =
    AsyncNotifierProvider<DailyUserStatusViewModel, DailyUserStatus>(
  DailyUserStatusViewModel.new,
);

class DailyUserStatusViewModel extends AsyncNotifier<DailyUserStatus> {
  late DailyUserStatusRepository _repo;

  @override
  Future<DailyUserStatus> build() async {
    _repo = ref.watch(dailyUserStatusRepositoryProvider);
    return await _repo.compileAndProcessStatus();
  }

  Future<void> refreshStatus() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      return await _repo.compileAndProcessStatus();
    });
  }

  Future<void> analyzeNow() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      return await _repo.compileAndProcessStatus(forceAnalysis: true);
    });
  }
}

final dailyStatusHistoryProvider =
    FutureProvider<List<DailyUserStatus>>((ref) async {
  final repo = ref.watch(dailyUserStatusRepositoryProvider);
  return await repo.getStatusHistory(days: 14);
});
