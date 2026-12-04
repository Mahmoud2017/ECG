import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/utils/errors.dart';
import '../data/ecg_case.dart';
import '../data/ecg_case_repository.dart';

enum AnalysisStatus { idle, uploading, success, failure }

class AnalysisState extends Equatable {
  const AnalysisState({this.status = AnalysisStatus.idle, this.uploaded = 0, this.total = 0, this.ecgCase, this.error});

  final AnalysisStatus status;
  final int uploaded;
  final int total;
  final EcgCase? ecgCase; // on success
  final String? error;

  @override
  List<Object?> get props => [status, uploaded, total, ecgCase, error];
}

/// Uploads the images, saves the request and starts the analysis. The live progress
/// (features, result) is followed on the result page.
class AnalysisCubit extends Cubit<AnalysisState> {
  AnalysisCubit(this._cases) : super(const AnalysisState());

  final EcgCaseRepository _cases;

  Future<void> submit(AnalysisRequest request) async {
    emit(AnalysisState(status: AnalysisStatus.uploading, total: request.imagePaths.length));
    try {
      final ecgCase = await _cases.submit(
        request,
        onProgress: (done, total) {
          if (!isClosed) emit(AnalysisState(status: AnalysisStatus.uploading, uploaded: done, total: total));
        },
      );
      emit(AnalysisState(status: AnalysisStatus.success, ecgCase: ecgCase));
    } catch (e) {
      emit(AnalysisState(status: AnalysisStatus.failure, error: errorKey(e)));
    }
  }

  void reset() => emit(const AnalysisState());
}
