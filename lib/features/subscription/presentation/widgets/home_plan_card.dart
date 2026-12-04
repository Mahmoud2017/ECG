import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/state/load_cubit.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/crown_icon.dart';
import '../../data/subscription.dart';
import '../subscription_cubit.dart';
import 'subscription_widgets.dart';

typedef _SubBuilder =
    Widget Function(
      BuildContext context,
      LoadState<SubscriptionOverview> state,
    );

Widget _watch(_SubBuilder builder) =>
    BlocBuilder<SubscriptionCubit, LoadState<SubscriptionOverview>>(
      bloc: sl<SubscriptionCubit>(),
      builder: builder,
    );

/// Small pill beside the Home greeting naming the plan; hidden until there is one.
class PlanChip extends StatelessWidget {
  const PlanChip({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _watch((context, state) {
    final sub = state.data?.subscription;
    if (sub == null) return const SizedBox.shrink();
    final paid = sub.isActive && !sub.package.isFree;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fg = paid
        ? (dark ? const Color(0xFF9DBBFF) : AppColors.primary)
        : Theme.of(context).hintColor;
    final bg = paid
        ? AppColors.primary.withValues(alpha: dark ? 0.25 : 0.1)
        : (dark ? Colors.white10 : AppColors.fieldFill);
    final label = sub.package.isFree
        ? context.tr('sub_free')
        : sub.package.name;
    return Semantics(
      button: true,
      label: '$label, ${context.tr('subscription')}',
      excludeSemantics: true,
      child: Material(
        color: bg,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CrownIcon(size: 16, color: fg),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  });
}

/// Home card: current plan, status, expiry and what's left of each quota.
class HomePlanCard extends StatelessWidget {
  const HomePlanCard({super.key, required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => _watch((context, state) {
    final o = state.data;
    // Nothing to show until loaded; a failed load stays out of the way on Home.
    if (o == null) return const SizedBox.shrink();
    final sub = o.subscription;
    final text = Theme.of(context).textTheme;
    final hint = Theme.of(context).hintColor;
    final paidActive = sub != null && sub.isActive && !sub.package.isFree;

    final String subtitle;
    if (sub == null) {
      subtitle = context.tr('sub_none_body');
    } else if (sub.expiresAt != null) {
      subtitle = trArgs(
        context,
        sub.isActive ? 'sub_expires_on' : 'sub_expired_on',
        {'date': formatDate(context, sub.expiresAt!)},
      );
    } else {
      subtitle = sub.package.brief ?? '';
    }

    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: OutlinedCard(
        padding: const EdgeInsets.all(16),
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: paidActive
                        ? AppColors.primary.withValues(alpha: 0.1)
                        : hint.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: CrownIcon(
                    size: 22,
                    color: paidActive ? AppColors.primary : hint,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            sub?.package.name ?? context.tr('sub_none_title'),
                            style: text.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (sub != null)
                            StatusPill(status: sub.effectiveStatus),
                        ],
                      ),
                      if (subtitle.isNotEmpty)
                        Text(
                          subtitle,
                          style: text.bodySmall?.copyWith(color: hint),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                if (paidActive)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        context.tr('sub_manage'),
                        style: text.labelLarge?.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.primary,
                        size: 20,
                      ),
                    ],
                  ),
              ],
            ),
            if (sub != null) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _QuotaTile(
                      label: context.tr('sub_ecg_analyses'),
                      used: sub.usedAnalytics,
                      limit: sub.package.analyticsCount,
                      muted: !sub.isActive,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _QuotaTile(
                      label: context.tr('sub_image_analyses'),
                      used: sub.usedImageAnalysis,
                      limit: sub.package.imageAnalysisCount,
                      muted: !sub.isActive,
                    ),
                  ),
                ],
              ),
            ],
            if (!paidActive) ...[
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: onOpen,
                style: OutlinedButton.styleFrom(
                  shape: const StadiumBorder(),
                  minimumSize: const Size.fromHeight(44),
                  foregroundColor: AppColors.brand,
                  side: const BorderSide(color: AppColors.brand),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      context.tr('sub_see_plans'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.chevron_right_rounded, size: 20),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  });
}

/// "166 left of 200" with a thin bar; amber at 80% used. A null [limit] means unlimited.
class _QuotaTile extends StatelessWidget {
  const _QuotaTile({
    required this.label,
    required this.used,
    required this.limit,
    required this.muted,
  });

  final String label;
  final int used;
  final int? limit;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hint = Theme.of(context).hintColor;
    final unlimited = limit == null;
    final fraction = unlimited || limit == 0
        ? 0.0
        : (used / limit!).clamp(0.0, 1.0);
    final low = !unlimited && !muted && fraction >= 0.8;
    final left = unlimited ? 0 : (limit! - used).clamp(0, limit!);

    final bg = low
        ? (dark
              ? AppColors.warning.withValues(alpha: 0.15)
              : const Color(0xFFFFF7E6))
        : (dark ? Colors.white.withValues(alpha: 0.06) : AppColors.fieldFill);
    final labelColor = low
        ? (dark ? const Color(0xFFFBBF24) : const Color(0xFF92400E))
        : hint;
    final numberColor = low
        ? (dark ? const Color(0xFFFCD34D) : const Color(0xFF78350F))
        : null;
    final barColor = muted ? hint : (low ? AppColors.warning : AppColors.brand);
    final track = low
        ? (dark ? Colors.white12 : const Color(0xFFFDE7B8))
        : (dark ? Colors.white12 : const Color(0xFFE1E7F0));

    final big = unlimited ? context.tr('sub_unlimited') : '$left';
    final small = unlimited
        ? ''
        : trArgs(context, 'sub_left_of', {'limit': limit!});

    return Semantics(
      label: unlimited ? '$label: $big' : '$label: $big $small',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(fontSize: 12, color: labelColor),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: big,
                    style: TextStyle(
                      fontSize: unlimited ? 16 : 20,
                      fontWeight: FontWeight.w600,
                      color: numberColor,
                    ),
                  ),
                  if (small.isNotEmpty)
                    TextSpan(
                      text: ' $small',
                      style: TextStyle(fontSize: 12, color: labelColor),
                    ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: unlimited ? 0 : fraction,
                minHeight: 6,
                color: barColor,
                backgroundColor: track,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
