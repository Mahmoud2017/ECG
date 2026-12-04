import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/state/load_cubit.dart';
import '../../../core/utils/errors.dart';
import '../data/subscription.dart';
import '../data/subscription_repository.dart';

/// App-wide: the Settings card and the Subscription page share one load.
class SubscriptionCubit extends Cubit<LoadState<SubscriptionOverview>> {
  SubscriptionCubit(this._repo)
    : super(const LoadState<SubscriptionOverview>());

  final SubscriptionRepository _repo;

  Future<void> load() async {
    emit(LoadState(status: LoadStatus.loading, data: state.data));
    try {
      emit(
        LoadState(
          status: LoadStatus.success,
          data: await _repo.fetch().timeout(loadTimeout),
        ),
      );
    } catch (e) {
      emit(
        LoadState(
          status: LoadStatus.failure,
          data: state.data,
          error: errorKey(e),
        ),
      );
    }
  }

  /// Returns an l10n error key, or null on success.
  Future<String?> cancel() async {
    final sub = state.data?.subscription;
    if (sub == null) return null;
    try {
      await _repo.cancel(sub.id);
      await load();
      return null;
    } catch (e) {
      return errorKey(e);
    }
  }

  void clear() => emit(const LoadState<SubscriptionOverview>());
}
