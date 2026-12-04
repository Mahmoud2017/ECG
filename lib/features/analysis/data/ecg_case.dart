import 'package:equatable/equatable.dart';

/// What the doctor submits: ECG images + basic patient info (supabase/ecg_requests.sql).
class AnalysisRequest {
  const AnalysisRequest({
    required this.imagePaths,
    required this.patientCode,
    required this.age,
    required this.sex,
    required this.htn,
    required this.dm,
    this.complaint,
    this.notes,
  });

  final List<String> imagePaths; // local files
  final String patientCode;
  final int age;
  final String sex; // male | female | other
  final bool htn;
  final bool dm;
  final String? complaint; // C/o
  final String? notes;
}

enum CaseStatus { uploading, analyzing, completed, failed }

CaseStatus _statusFrom(String? v) =>
    CaseStatus.values.firstWhere((s) => s.name == v, orElse: () => CaseStatus.uploading);

/// One ECG analysis with its patient info: a row of public.ecg_requests (the only table).
/// n8n fills the five features and `ai_result`; when a stored case in public.cases has the
/// same five features its result is used instead ([fromStoredCase]).
class EcgCase extends Equatable {
  const EcgCase({
    required this.id,
    required this.createdAt,
    required this.status,
    required this.patientCode,
    this.age,
    this.gender,
    this.htn,
    this.dm,
    this.complaint,
    this.notes,
    this.imagePaths = const [],
    this.axis,
    this.bundleMorphology,
    this.transition,
    this.qrsDuration,
    this.prInterval,
    this.aiResult,
    this.aiResultRaw,
    this.resultSource,
    this.matchedCaseNumber,
    this.matchedAblationLocation,
    this.matchedEcho,
    this.error,
  });

  final String id;
  final DateTime createdAt;
  final CaseStatus status;
  final String patientCode;
  final int? age;
  final String? gender;
  final bool? htn;
  final bool? dm;
  final String? complaint;
  final String? notes;
  final List<String> imagePaths;

  final String? axis;
  final String? bundleMorphology;
  final String? transition;
  final String? qrsDuration;
  final String? prInterval;
  final String? aiResult;
  final String? aiResultRaw;
  final String? resultSource; // ai | case_match
  final int? matchedCaseNumber;
  final String? matchedAblationLocation;
  final String? matchedEcho;
  final String? error;

  /// The five features in display order: (l10n key, value).
  List<(String, String?)> get features => [
        ('feature_axis', axis),
        ('feature_bundle', bundleMorphology),
        ('feature_transition', transition),
        ('feature_qrs', qrsDuration),
        ('feature_pr', prInterval),
      ];

  int get featuresDone => features.where((f) => f.$2 != null && f.$2!.trim().isNotEmpty).length;
  bool get isDone => status == CaseStatus.completed || status == CaseStatus.failed;
  bool get fromStoredCase => resultSource == 'case_match';

  /// A patient saved by the old app (no images, no analysis): see merge_patients_into_ecg_requests.sql.
  bool get isLegacy => error == 'legacy_patient';

  factory EcgCase.fromJson(Map<String, dynamic> j) {
    String? s(String k) {
      final v = j[k]?.toString().trim();
      return v == null || v.isEmpty ? null : v;
    }

    return EcgCase(
      id: j['id'].toString(),
      createdAt: DateTime.tryParse(j['created_at']?.toString() ?? '')?.toLocal() ?? DateTime.now(),
      status: _statusFrom(j['status'] as String?),
      patientCode: s('patient_code') ?? '',
      age: (j['age'] as num?)?.toInt(),
      gender: s('gender'),
      htn: j['htn'] as bool?,
      dm: j['dm'] as bool?,
      complaint: s('complaint'),
      notes: s('notes'),
      imagePaths: (j['image_paths'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      axis: s('axis'),
      bundleMorphology: s('bundle_morphology'),
      transition: s('transition'),
      qrsDuration: s('qrs_duration'),
      prInterval: s('pr_interval'),
      aiResult: s('ai_result'),
      aiResultRaw: s('ai_result_raw'),
      resultSource: s('result_source'),
      matchedCaseNumber: (j['matched_case_number'] as num?)?.toInt(),
      matchedAblationLocation: s('matched_ablation_location'),
      matchedEcho: s('matched_echo'),
      error: s('error'),
    );
  }

  @override
  List<Object?> get props => [
        id, patientCode, status, axis, bundleMorphology, transition, qrsDuration, prInterval,
        aiResult, resultSource, matchedCaseNumber, error, imagePaths,
      ];
}
