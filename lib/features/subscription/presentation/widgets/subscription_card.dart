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

/// Settings entry point: plan, status and ECG usage at a glance.
class SubscriptionCard extends StatelessWidget {
  const SubscriptionCard({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final hint = Theme.of(context).hintColor;
    return BlocBuilder<SubscriptionCubit, LoadState<SubscriptionOverview>>(
      bloc: sl<SubscriptionCubit>(),
      builder: (context, state) {
        final sub = state.data?.subscription;
        final String subtitle;
        if (state.data == null) {
          subtitle = state.status == LoadStatus.failure
              ? context.tr('sub_tap_to_view')
              : '…';
        } else if (sub == null) {
          subtitle = context.tr('sub_none_title');
        } else if (sub.expiresAt == null) {
          subtitle = sub.package.name;
        } else {
          final date = formatDate(context, sub.expiresAt!);
          subtitle =
              '${sub.package.name} · ${trArgs(context, sub.isActive ? 'sub_expires_on' : 'sub_expired_on', {'date': date})}';
        }

        return OutlinedCard(
          padding: const EdgeInsets.all(16),
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: const CrownIcon(color: AppColors.primary, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr('subscription'),
                          style: text.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          subtitle,
                          style: text.bodySmall?.copyWith(color: hint),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (sub != null) ...[
                    const SizedBox(width: 8),
                    StatusPill(status: sub.effectiveStatus),
                  ],
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
              if (sub != null && sub.isActive) ...[
                const SizedBox(height: 12),
                UsageMeter(
                  icon: Icons.monitor_heart_outlined,
                  label: context.tr('sub_ecg_analyses'),
                  used: sub.usedAnalytics,
                  limit: sub.package.analyticsCount,
                  compact: true,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
