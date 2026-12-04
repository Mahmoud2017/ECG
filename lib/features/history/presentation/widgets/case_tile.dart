import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/widgets/common.dart';
import '../../../analysis/data/ecg_case.dart';
import '../../../analysis/presentation/analysis_result_page.dart';

/// One ECG analysis in Home / History.
class CaseTile extends StatelessWidget {
  const CaseTile({super.key, required this.ecgCase});

  final EcgCase ecgCase;

  @override
  Widget build(BuildContext context) {
    final a = ecgCase;
    final legacy = a.isLegacy;
    final color = legacy ? Theme.of(context).colorScheme.primary : caseStatusColor(context, a.status);
    final subtitle = legacy
        ? [
            if (a.age != null) '${context.tr('age')}: ${a.age}',
            if (a.gender != null) context.tr('sex_${a.gender}'),
          ].join(' · ')
        : a.status == CaseStatus.completed && a.aiResult != null
            ? a.aiResult!
            : context.tr('status_${a.status.name}');
    final text = Theme.of(context).textTheme;
    final date = DateFormat.yMMMd(Localizations.localeOf(context).languageCode).format(a.createdAt);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.all(12),
        onTap: () => context.push(Routes.analysisResult, extra: a),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: color.withValues(alpha: 0.12),
              child: Icon(Icons.monitor_heart_rounded, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a.patientCode, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(color: legacy ? null : color),
                  ),
                  Text(date, style: text.bodySmall),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
      ),
    );
  }
}
