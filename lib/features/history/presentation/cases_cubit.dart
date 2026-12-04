import '../../../core/state/load_cubit.dart';
import '../../analysis/data/ecg_case.dart';
import '../../analysis/data/ecg_case_repository.dart';

/// All ECG analyses of the signed-in doctor (newest first).
/// Shared by Home (stats + recent) and History.
class CasesCubit extends LoadCubit<List<EcgCase>> {
  CasesCubit(EcgCaseRepository repo) : super(() => repo.list());
}
