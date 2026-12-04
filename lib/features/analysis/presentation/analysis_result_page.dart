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
      appBar: TitleAppBar(title: context.tr('analysis_result')),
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
              else if (c.status == CaseStatus.completed)
                _Banner(icon: Icons.info_outline_rounded, color: AppColors.warning, text: context.tr('no_result_hint'))
              else if (slow)
                _Banner(icon: Icons.hourglass_bottom_rounded, color: AppColors.warning, text: context.tr('analysis_slow')),
              if (c.notes != null) ...[
                const SizedBox(height: 12),
                _Section(
                  title: context.tr('clinical_notes'),
                  child: Text(c.notes!, style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.45)),
                ),
              ],
              const SizedBox(height: 16),
              const _Disclaimer(),
            ],
          );
        },
      ),
    );
  }
}

Color _borderColor(BuildContext context) {
  final theme = Theme.of(context);
  return theme.brightness == Brightness.dark ? theme.colorScheme.outlineVariant : AppColors.fieldBorder;
}

Color _fillColor(BuildContext context) => Theme.of(context).inputDecorationTheme.fillColor ?? AppColors.fieldFill;

/// White bordered card with the upload screen's "• SECTION TITLE" header.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderColor(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: theme.colorScheme.primary, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title.toUpperCase(),
                  style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 0.8),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.ecgCase});

  final EcgCase ecgCase;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final c = ecgCase;
    final color = caseStatusColor(context, c.status);
    final locale = Localizations.localeOf(context).languageCode;
    final meta = [
      if (c.age != null) '${c.age} ${context.tr('years_short')}',
      if (c.gender != null) context.tr('sex_${c.gender}'),
    ].join(' · ');

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderColor(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 5, color: color),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 16, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
                          child: Icon(Icons.monitor_heart_rounded, color: color, size: 26),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                c.patientCode,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 0.3),
                              ),
                              if (meta.isNotEmpty) Text(meta, style: text.bodySmall?.copyWith(color: theme.hintColor)),
                            ],
                          ),
                        ),
                        _StatusPill(status: c.status, color: color),
                      ],
                    ),
                    if (c.htn == true || c.dm == true) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (c.htn == true) _Tag(label: context.tr('htn_full')),
                          if (c.dm == true) _Tag(label: context.tr('dm_full')),
                        ],
                      ),
                    ],
                    if (c.complaint != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: _fillColor(context), borderRadius: BorderRadius.circular(14)),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.healing_outlined, size: 18, color: theme.colorScheme.primary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(context.tr('complaint'), style: text.labelSmall?.copyWith(color: theme.hintColor)),
                                  const SizedBox(height: 2),
                                  Text(c.complaint!, style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(Icons.event_outlined, size: 15, color: theme.hintColor),
                        const SizedBox(width: 4),
                        Text(DateFormat.yMMMd(locale).add_jm().format(c.createdAt), style: text.bodySmall?.copyWith(color: theme.hintColor)),
                        if (c.imagePaths.isNotEmpty) ...[
                          const SizedBox(width: 12),
                          Icon(Icons.image_outlined, size: 15, color: theme.hintColor),
                          const SizedBox(width: 4),
                          Text('${c.imagePaths.length}', style: text.bodySmall?.copyWith(color: theme.hintColor)),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status, required this.color});

  final CaseStatus status;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final running = status == CaseStatus.uploading || status == CaseStatus.analyzing;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (running)
            SizedBox(width: 11, height: 11, child: CircularProgressIndicator(strokeWidth: 1.8, color: color))
          else
            Icon(status == CaseStatus.completed ? Icons.check_circle_rounded : Icons.cancel_rounded, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            context.tr('status_${status.name}'),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(8)),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: primary, fontWeight: FontWeight.w600),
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
          final theme = Theme.of(context);
          return _Section(
            title: context.tr('ecg_images'),
            trailing: Text('${list.length}', style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 130,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, i) => _Thumb(url: list[i], index: i + 1),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.zoom_in_rounded, size: 15, color: theme.hintColor),
                    const SizedBox(width: 4),
                    Text(context.tr('tap_to_zoom'), style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
                  ],
                ),
              ],
            ),
          );
        },
      );
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.url, required this.index});

  final String url;
  final int index;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => showDialog<void>(
        context: context,
        builder: (_) => Dialog(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: InteractiveViewer(maxScale: 5, child: Image.network(url)),
        ),
      ),
      child: Container(
        width: 180,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _borderColor(context)),
          color: _fillColor(context),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              url,
              fit: BoxFit.cover,
              loadingBuilder: (_, child, progress) =>
                  progress == null ? child : const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
              errorBuilder: (_, _, _) => Icon(Icons.broken_image_outlined, color: Theme.of(context).hintColor),
            ),
            PositionedDirectional(
              top: 8,
              start: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(8)),
                child: Text('$index', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeaturesCard extends StatelessWidget {
  const _FeaturesCard({required this.ecgCase});

  final EcgCase ecgCase;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = ecgCase;
    final running = !c.isDone;
    final total = c.features.length;
    final done = c.featuresDone;
    return _Section(
      title: context.tr('ecg_measurements'),
      trailing: Text(
        '$done/$total',
        style: theme.textTheme.labelLarge?.copyWith(
          color: done == total ? AppColors.success : theme.colorScheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
      child: Column(
        children: [
          // One segment per measurement.
          Row(
            children: [
              for (var i = 0; i < total; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    height: 6,
                    decoration: BoxDecoration(
                      color: c.features[i].$2 != null
                          ? AppColors.success
                          : theme.colorScheme.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          for (final (i, (key, value)) in c.features.indexed) ...[
            if (i > 0) const SizedBox(height: 8),
            _FeatureTile(label: context.tr(key), value: value, running: running),
          ],
        ],
      ),
    );
  }
}

/// One measurement: label on top, value underneath with room for long text.
class _FeatureTile extends StatelessWidget {
  const _FeatureTile({required this.label, required this.value, required this.running});

  final String label;
  final String? value;
  final bool running;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final v = value;
    final short = v != null && v.length <= 24;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(color: _fillColor(context), borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 18,
                height: 18,
                child: v != null
                    ? const Icon(Icons.check_circle_rounded, size: 18, color: AppColors.success)
                    : running
                        ? const Padding(padding: EdgeInsets.all(2), child: CircularProgressIndicator(strokeWidth: 2))
                        : Icon(Icons.remove_circle_outline_rounded, size: 18, color: theme.hintColor),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: text.labelMedium?.copyWith(color: theme.hintColor, fontWeight: FontWeight.w600),
                ),
              ),
              if (short)
                Text(v, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700))
              else if (v == null)
                Text(running ? context.tr('waiting') : '—', style: text.bodySmall?.copyWith(color: theme.hintColor)),
            ],
          ),
          if (v != null && !short) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 26),
              child: Text(v, style: text.bodyMedium?.copyWith(height: 1.45, fontWeight: FontWeight.w500)),
            ),
          ],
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
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final c = ecgCase;
    final matched = c.fromStoredCase;
    final accent = matched ? AppColors.success : theme.colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: accent.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(matched ? Icons.fact_check_rounded : Icons.auto_awesome_rounded, size: 15, color: accent),
                const SizedBox(width: 6),
                Text(
                  matched
                      ? context.tr('source_case_match').replaceAll('{n}', '${c.matchedCaseNumber ?? ''}')
                      : context.tr('source_ai'),
                  style: text.labelSmall?.copyWith(color: accent, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(context.tr('ai_result_title').toUpperCase(),
              style: text.labelSmall?.copyWith(color: theme.hintColor, letterSpacing: 0.8, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(c.aiResult!, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700, height: 1.4)),
          if (c.matchedAblationLocation != null || c.matchedEcho != null) ...[
            const SizedBox(height: 14),
            if (c.matchedAblationLocation != null)
              _InfoRow(icon: Icons.my_location_rounded, label: context.tr('ablation_location'), value: c.matchedAblationLocation!),
            if (c.matchedAblationLocation != null && c.matchedEcho != null) const SizedBox(height: 8),
            if (c.matchedEcho != null) _InfoRow(icon: Icons.graphic_eq_rounded, label: context.tr('echo'), value: c.matchedEcho!),
          ],
          if (matched && c.aiResultRaw != null && c.aiResultRaw != c.aiResult) ...[
            const SizedBox(height: 8),
            _InfoRow(icon: Icons.auto_awesome_outlined, label: context.tr('ai_raw_result'), value: c.aiResultRaw!),
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: theme.colorScheme.surface, borderRadius: BorderRadius.circular(14)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.labelSmall?.copyWith(color: theme.hintColor)),
                const SizedBox(height: 2),
                Text(value, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, height: 1.4)),
              ],
            ),
          ),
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
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.4))),
          ],
        ),
      );
}

class _Disclaimer extends StatelessWidget {
  const _Disclaimer();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.verified_user_outlined, size: 16, color: theme.hintColor),
        const SizedBox(width: 8),
        Expanded(
          child: Text(context.tr('ai_disclaimer'), style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor, height: 1.4)),
        ),
      ],
    );
  }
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
      appBar: TitleAppBar(title: c?.patientCode ?? ''),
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
