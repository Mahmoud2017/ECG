import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/di/injector.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../history/presentation/cases_cubit.dart';
import '../data/ecg_case.dart';
import '../data/ecg_case_repository.dart';

Color caseStatusColor(BuildContext context, CaseStatus s) => switch (s) {
      CaseStatus.completed => AppColors.success,
      CaseStatus.failed => AppColors.danger,
      _ => Theme.of(context).colorScheme.primary,
    };

/// Follows one ECG analysis live: the five features appear as n8n writes them,
/// then the final result (from a matching stored case, or from the AI).
class AnalysisResultPage extends StatefulWidget {
  const AnalysisResultPage({super.key, this.ecgCase});

  final EcgCase? ecgCase;

  @override
  State<AnalysisResultPage> createState() => _AnalysisResultPageState();
}

class _AnalysisResultPageState extends State<AnalysisResultPage> {
  static const _slowAfter = Duration(minutes: 3);

  Stream<EcgCase>? _stream;
  Future<List<String>>? _imageUrls;
  List<String> _imagePaths = const [];
  Timer? _tick;
  bool _reloadedHistory = false;

  EcgCase? get _initial => widget.ecgCase;

  @override
  void initState() {
    super.initState();
    final c = _initial;
    if (c != null && !c.isLegacy) {
      _stream = sl<EcgCaseRepository>().watch(c.id);
      if (!c.isDone) _tick = Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _onCase(EcgCase c) {
    if (c.imagePaths.isNotEmpty && c.imagePaths.join() != _imagePaths.join()) {
      _imagePaths = c.imagePaths;
      _imageUrls = sl<EcgCaseRepository>().imageUrls(c.imagePaths);
    }
    if (c.isDone) {
      _tick?.cancel();
      if (!_reloadedHistory && !(_initial?.isDone ?? false)) {
        _reloadedHistory = true;
        scheduleMicrotask(() => sl<CasesCubit>().load());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_stream == null) return _PatientOnly(ecgCase: widget.ecgCase);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('analysis_result'))),
      body: StreamBuilder<EcgCase>(
        stream: _stream,
        initialData: _initial,
        builder: (context, snap) {
          final c = snap.data!;
          _onCase(c);
          final slow = !c.isDone && DateTime.now().difference(c.createdAt) > _slowAfter;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              _HeaderCard(ecgCase: c),
              if (_imageUrls != null) ...[
                const SizedBox(height: 12),
                _Images(urls: _imageUrls!),
              ],
              const SizedBox(height: 12),
              _FeaturesCard(ecgCase: c),
              const SizedBox(height: 12),
              if (c.status == CaseStatus.failed)
                _Banner(icon: Icons.error_outline_rounded, color: AppColors.danger, text: context.tr('analysis_failed'))
              else if (c.aiResult != null)
                _ResultCard(ecgCase: c)
              else if (slow)
                _Banner(icon: Icons.hourglass_bottom_rounded, color: AppColors.warning, text: context.tr('analysis_slow')),
              if (c.notes != null) ...[
                const SizedBox(height: 12),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.tr('clinical_notes'), style: Theme.of(context).textTheme.labelLarge),
                      const SizedBox(height: 4),
                      Text(c.notes!),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Text(
                context.tr('ai_disclaimer'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).hintColor),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.ecgCase});

  final EcgCase ecgCase;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = ecgCase;
    final color = caseStatusColor(context, c.status);
    final locale = Localizations.localeOf(context).languageCode;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(c.patientCode, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!c.isDone) ...[
                      SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2, color: color)),
                      const SizedBox(width: 6),
                    ],
                    Text(context.tr('status_${c.status.name}'), style: TextStyle(color: color, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            [
              if (c.age != null) '${context.tr('age')}: ${c.age}',
              if (c.gender != null) context.tr('sex_${c.gender}'),
              if (c.htn == true) context.tr('htn'),
              if (c.dm == true) context.tr('dm'),
            ].join(' · '),
            style: text.bodySmall,
          ),
          Text(DateFormat.yMMMd(locale).add_jm().format(c.createdAt), style: text.bodySmall),
          if (c.complaint != null) ...[
            const SizedBox(height: 8),
            Text('${context.tr('complaint')}: ${c.complaint}', style: text.bodyMedium),
          ],
        ],
      ),
    );
  }
}

class _Images extends StatelessWidget {
  const _Images({required this.urls});

  final Future<List<String>> urls;

  @override
  Widget build(BuildContext context) => FutureBuilder<List<String>>(
        future: urls,
        builder: (context, snap) {
          final list = snap.data ?? const [];
          if (list.isEmpty) return const SizedBox.shrink();
          return SizedBox(
            height: 120,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) => GestureDetector(
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (_) => Dialog(child: InteractiveViewer(child: Image.network(list[i]))),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    list[i],
                    width: 160,
                    height: 120,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox(width: 160, child: Icon(Icons.broken_image_outlined)),
                  ),
                ),
              ),
            ),
          );
        },
      );
}

class _FeaturesCard extends StatelessWidget {
  const _FeaturesCard({required this.ecgCase});

  final EcgCase ecgCase;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = ecgCase;
    final running = !c.isDone;
    final total = c.features.length;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(context.tr('ecg_measurements'), style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600))),
              Text('${c.featuresDone}/$total', style: text.labelLarge),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: c.featuresDone / total,
            borderRadius: BorderRadius.circular(4),
          ),
          const SizedBox(height: 8),
          for (final (key, value) in c.features)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: value != null
                        ? const Icon(Icons.check_circle_rounded, size: 20, color: AppColors.success)
                        : running
                            ? const Padding(padding: EdgeInsets.all(2), child: CircularProgressIndicator(strokeWidth: 2))
                            : Icon(Icons.remove_circle_outline_rounded, size: 20, color: Theme.of(context).hintColor),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(context.tr(key), style: text.bodyMedium)),
                  const SizedBox(width: 8),
                  Flexible(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: Text(
                        value ?? (running ? context.tr('waiting') : '—'),
                        key: ValueKey(value),
                        textAlign: TextAlign.end,
                        style: value == null
                            ? text.bodySmall?.copyWith(color: Theme.of(context).hintColor)
                            : text.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.ecgCase});

  final EcgCase ecgCase;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = ecgCase;
    final matched = c.fromStoredCase;
    final accent = matched ? AppColors.success : Theme.of(context).colorScheme.primary;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(matched ? Icons.fact_check_rounded : Icons.auto_awesome_rounded, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  matched
                      ? context.tr('source_case_match').replaceAll('{n}', '${c.matchedCaseNumber ?? ''}')
                      : context.tr('source_ai'),
                  style: text.labelLarge?.copyWith(color: accent, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(context.tr('ai_result_title'), style: text.bodySmall),
          const SizedBox(height: 2),
          Text(c.aiResult!, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700, height: 1.4)),
          if (c.matchedAblationLocation != null) ...[
            const Divider(height: 24),
            Text(context.tr('ablation_location'), style: text.bodySmall),
            Text(c.matchedAblationLocation!, style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
          ],
          if (c.matchedEcho != null) ...[
            const SizedBox(height: 8),
            Text(context.tr('echo'), style: text.bodySmall),
            Text(c.matchedEcho!, style: text.bodyMedium),
          ],
          if (matched && c.aiResultRaw != null && c.aiResultRaw != c.aiResult) ...[
            const Divider(height: 24),
            Text(context.tr('ai_raw_result'), style: text.bodySmall),
            Text(c.aiResultRaw!, style: text.bodyMedium),
          ],
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(16)),
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 10),
            Expanded(child: Text(text)),
          ],
        ),
      );
}

/// A patient saved by the old app: patient info only, no images or analysis.
class _PatientOnly extends StatelessWidget {
  const _PatientOnly({required this.ecgCase});

  final EcgCase? ecgCase;

  @override
  Widget build(BuildContext context) {
    final c = ecgCase;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(c?.patientCode ?? '')),
      body: c == null
          ? EmptyState(message: context.tr('no_reports'))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.patientCode, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text(
                        [
                          if (c.age != null) '${context.tr('age')}: ${c.age}',
                          if (c.gender != null) context.tr('sex_${c.gender}'),
                        ].join(' · '),
                        style: text.bodySmall,
                      ),
                      Text(
                        DateFormat.yMMMd(Localizations.localeOf(context).languageCode).add_jm().format(c.createdAt),
                        style: text.bodySmall,
                      ),
                      if (c.notes != null) ...[
                        const Divider(height: 24),
                        Text(context.tr('clinical_notes'), style: text.labelLarge),
                        const SizedBox(height: 4),
                        Text(c.notes!),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                EmptyState(message: context.tr('no_saved_analysis')),
              ],
            ),
    );
  }
}
