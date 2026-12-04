import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../analysis/data/ecg_case.dart';
import '../../../analysis/presentation/analysis_result_page.dart';

/// One ECG analysis in Home / History: patient, status, result (or live progress)
/// and the key measurements, in the bordered card style of the upload screen.
class CaseTile extends StatelessWidget {
  const CaseTile({super.key, required this.ecgCase});

  final EcgCase ecgCase;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final c = ecgCase;
    final locale = Localizations.localeOf(context).languageCode;
    final border = theme.brightness == Brightness.dark ? theme.colorScheme.outlineVariant : AppColors.fieldBorder;
    final color = c.isLegacy ? theme.hintColor : caseStatusColor(context, c.status);

    final meta = [
      if (c.age != null) '${c.age} ${context.tr('years_short')}',
      if (c.gender != null) context.tr('sex_${c.gender}'),
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: theme.colorScheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: border)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(Routes.analysisResult, extra: c),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 5, color: color), // status accent
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Patient + status
                        Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                              child: Icon(Icons.monitor_heart_rounded, color: color, size: 22),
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
                                    style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 0.3),
                                  ),
                                  if (meta.isNotEmpty)
                                    Text(meta, style: text.bodySmall?.copyWith(color: theme.hintColor)),
                                ],
                              ),
                            ),
                            if (!c.isLegacy) _StatusPill(status: c.status, color: color),
                          ],
                        ),
                        // History tags
                        if (c.htn == true || c.dm == true || c.complaint != null) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              if (c.htn == true) const _Tag(label: 'HTN'),
                              if (c.dm == true) const _Tag(label: 'DM'),
                              if (c.complaint != null) _Tag(label: '${context.tr('co_short')}: ${c.complaint}', icon: Icons.healing_outlined),
                            ],
                          ),
                        ],
                        const SizedBox(height: 12),
                        _Body(ecgCase: c, color: color),
                        const SizedBox(height: 12),
                        // Footer
                        Row(
                          children: [
                            Icon(Icons.event_outlined, size: 15, color: theme.hintColor),
                            const SizedBox(width: 4),
                            Text(
                              DateFormat.yMMMd(locale).add_jm().format(c.createdAt),
                              style: text.bodySmall?.copyWith(color: theme.hintColor),
                            ),
                            if (c.imagePaths.isNotEmpty) ...[
                              const SizedBox(width: 12),
                              Icon(Icons.image_outlined, size: 15, color: theme.hintColor),
                              const SizedBox(width: 4),
                              Text('${c.imagePaths.length}', style: text.bodySmall?.copyWith(color: theme.hintColor)),
                            ],
                            const Spacer(),
                            Text(
                              context.tr('view_details'),
                              style: text.labelMedium?.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.w600),
                            ),
                            Icon(Icons.chevron_right_rounded, size: 18, color: theme.colorScheme.primary),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Result, live progress or "no saved analysis", depending on the case's state.
class _Body extends StatelessWidget {
  const _Body({required this.ecgCase, required this.color});

  final EcgCase ecgCase;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final c = ecgCase;
    final fill = theme.inputDecorationTheme.fillColor ?? AppColors.fieldFill;

    if (c.isLegacy) {
      return Text(context.tr('no_saved_analysis_short'), style: text.bodySmall?.copyWith(color: theme.hintColor));
    }

    // Short measurement chips (Axis, QRS, PR). Long, sentence-like values are left
    // for the detail page, where they have room.
    bool short(String? v) => v != null && v.length <= 18;
    final chips = [
      if (short(c.axis)) ('Axis', c.axis!),
      if (short(c.qrsDuration)) ('QRS', c.qrsDuration!),
      if (short(c.prInterval)) ('PR', c.prInterval!),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (c.status == CaseStatus.completed && c.aiResult != null) ...[
            Row(
              children: [
                Icon(
                  c.fromStoredCase ? Icons.fact_check_rounded : Icons.auto_awesome_rounded,
                  size: 15,
                  color: c.fromStoredCase ? AppColors.success : theme.colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    c.fromStoredCase
                        ? context.tr('source_case_match').replaceAll('{n}', '${c.matchedCaseNumber ?? ''}')
                        : context.tr('source_ai'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.labelSmall?.copyWith(
                      color: c.fromStoredCase ? AppColors.success : theme.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              c.aiResult!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600, height: 1.35),
            ),
          ] else if (c.status == CaseStatus.failed) ...[
            Row(
              children: [
                const Icon(Icons.error_outline_rounded, size: 16, color: AppColors.danger),
                const SizedBox(width: 6),
                Expanded(child: Text(context.tr('analysis_failed'), style: text.bodySmall)),
              ],
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    c.status == CaseStatus.completed ? context.tr('no_result_returned') : context.tr('ecg_measurements'),
                    style: text.labelMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                Text('${c.featuresDone}/${c.features.length}', style: text.labelMedium?.copyWith(color: color)),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: c.featuresDone / c.features.length,
              minHeight: 6,
              color: color,
              backgroundColor: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(4),
            ),
          ],
          if (chips.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final (k, v) in chips) _Measure(label: k, value: v)],
            ),
          ],
        ],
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (running)
            SizedBox(width: 10, height: 10, child: CircularProgressIndicator(strokeWidth: 1.6, color: color))
          else
            Icon(status == CaseStatus.completed ? Icons.check_circle_rounded : Icons.cancel_rounded, size: 13, color: color),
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
  const _Tag({required this.label, this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      constraints: const BoxConstraints(maxWidth: 220),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: primary),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: primary, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _Measure extends StatelessWidget {
  const _Measure({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.brightness == Brightness.dark ? theme.colorScheme.outlineVariant : AppColors.fieldBorder),
      ),
      child: Text.rich(
        TextSpan(children: [
          TextSpan(text: '$label ', style: TextStyle(color: theme.hintColor)),
          TextSpan(text: value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.labelSmall,
      ),
    );
  }
}
