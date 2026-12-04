import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../profile/data/profile_repository.dart';
import 'ecg_case.dart';

/// Uploads ECG images to the doctor's Storage folder and follows the analysis live
/// (table public.ecg_requests, bucket `ecg-images` — see supabase/ecg_requests.sql).
class EcgCaseRepository {
  EcgCaseRepository(this._client);

  static const bucket = 'ecg-images';
  static const _table = 'ecg_requests';

  /// n8n downloads the images with these URLs, so they only need to outlive the run.
  static const _urlLifetime = Duration(days: 7);

  final SupabaseClient _client;

  String get _uid => _client.auth.currentUser!.id;

  StorageFileApi get _storage => _client.storage.from(bucket);

  /// Creates the request, uploads the images to `<doctor_id>/<request_id>/` and starts the
  /// analysis (analysis = true fires the n8n webhook). [onProgress] gets (uploaded, total).
  Future<EcgCase> submit(AnalysisRequest r, {void Function(int done, int total)? onProgress}) async {
    await ensureProfileRow(_client); // doctor_id -> profiles(id)
    final row = await _client
        .from(_table)
        .insert({
          'doctor_id': _uid,
          'patient_code': r.patientCode,
          'age': r.age,
          'gender': r.sex,
          'htn': r.htn,
          'dm': r.dm,
          'complaint': r.complaint,
          'notes': r.notes,
        })
        .select('id')
        .single();
    final id = row['id'].toString();

    try {
      final paths = <String>[];
      onProgress?.call(0, r.imagePaths.length);
      for (var i = 0; i < r.imagePaths.length; i++) {
        final local = r.imagePaths[i];
        final ext = local.toLowerCase().endsWith('.png') ? 'png' : 'jpg';
        final path = '$_uid/$id/${i + 1}.$ext';
        await _storage.upload(
          path,
          File(local),
          fileOptions: FileOptions(contentType: ext == 'png' ? 'image/png' : 'image/jpeg'),
        );
        paths.add(path);
        onProgress?.call(i + 1, r.imagePaths.length);
      }
      final urls = await _sign(paths, _urlLifetime);

      final updated = await _client
          .from(_table)
          .update({
            'image_paths': paths,
            'image_urls': urls,
            'ecg_v1': urls.isNotEmpty ? urls[0] : null,
            'ecg_v2': urls.length > 1 ? urls[1] : null,
            'analysis': true,
          })
          .eq('id', id)
          .select()
          .single();
      return EcgCase.fromJson(updated);
    } catch (_) {
      try {
        await _client.from(_table).update({'status': 'failed', 'error': 'upload_failed'}).eq('id', id);
      } catch (_) {}
      rethrow;
    }
  }

  /// The doctor's analyses, newest first.
  Future<List<EcgCase>> list({int? limit}) async {
    final query = _client.from(_table).select().eq('doctor_id', _uid).order('created_at', ascending: false);
    final rows = await (limit == null ? query : query.limit(limit));
    return rows.map(EcgCase.fromJson).toList();
  }

  /// The row now and on every change (Supabase Realtime), until the listener cancels.
  Stream<EcgCase> watch(String id) => _client
      .from(_table)
      .stream(primaryKey: ['id'])
      .eq('id', id)
      .where((rows) => rows.isNotEmpty)
      .map((rows) => EcgCase.fromJson(rows.first));

  /// Short-lived URLs to show the doctor's own images.
  Future<List<String>> imageUrls(List<String> paths) async {
    if (paths.isEmpty) return const [];
    return _sign(paths, const Duration(hours: 1));
  }

  Future<List<String>> _sign(List<String> paths, Duration lifetime) async {
    final results = await _storage.createSignedUrlsResult(paths, lifetime.inSeconds);
    return [
      for (final r in results)
        switch (r) {
          SignedUrlSuccess(:final signedUrl) => signedUrl,
          SignedUrlFailure(:final path, :final error) =>
            throw StorageException('Could not sign $path: $error'),
        },
    ];
  }

  /// Removes every image the doctor uploaded (used before deleting the account).
  Future<void> deleteAllImages() async {
    final rows = await _client.from(_table).select('image_paths').eq('doctor_id', _uid);
    final paths = [
      for (final r in rows) ...((r['image_paths'] as List?) ?? const []).map((e) => e.toString()),
    ];
    for (var i = 0; i < paths.length; i += 100) {
      await _storage.remove(paths.sublist(i, i + 100 > paths.length ? paths.length : i + 100));
    }
  }
}
