import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/injector.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/router/app_router.dart';
import '../../../core/state/load_cubit.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_dialog.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/crown_icon.dart';
import '../../../core/widgets/shimmer.dart';
import '../data/subscription.dart';
import 'subscription_cubit.dart';
import 'widgets/subscription_widgets.dart';

class SubscriptionPage extends StatefulWidget {
  const SubscriptionPage({super.key});

  @override
  State<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionPageState extends State<SubscriptionPage> {
  final _cubit = sl<SubscriptionCubit>();

  /// The plan the doctor tapped; null = their current plan (or the first one).
  String? _pickedId;
  bool _cancelling = false;

  @override
  void initState() {
    super.initState();
    _cubit.load();
  }

  /// Only active packages can be picked; falls back to the current plan, then the first active one.
  Package? _picked(SubscriptionOverview o) {
    final active = o.packages.where((p) => p.isActive).toList();
    if (active.isEmpty) return null;
    for (final id in [_pickedId, o.subscription?.package.id]) {
      final match = active.where((p) => p.id == id);
      if (match.isNotEmpty) return match.first;
    }
    return active.first;
  }

  Future<void> _changePlan(Package target) async {
    // No in-app payments yet: plan changes go through the team via Contact Us.
    final go = await showAppDialog(
      context,
      title: context.tr('sub_change_title'),
      message: trArgs(context, 'sub_change_body', {'name': target.name}),
      icon: Icons.workspace_premium_outlined,
      tag: target.name,
      confirmLabel: context.tr('contact_us'),
      cancelLabel: context.tr('cancel'),
    );
    if (go && mounted) context.push(Routes.contact);
  }

  Future<void> _cancel(Subscription sub) async {
    final ok = await showAppDialog(
      context,
      title: context.tr('sub_cancel'),
      message: trArgs(context, 'sub_cancel_confirm', {
        'name': sub.package.name,
      }),
      icon: Icons.cancel_outlined,
      confirmLabel: context.tr('sub_cancel_btn'),
      cancelLabel: context.tr('sub_keep'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _cancelling = true);
    final error = await _cubit.cancel();
    if (!mounted) return;
    setState(() => _cancelling = false);
    showSnack(context, error ?? 'sub_cancelled_msg', error: error != null);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: TitleAppBar(title: context.tr('subscription')),
      body: BlocBuilder<SubscriptionCubit, LoadState<SubscriptionOverview>>(
        bloc: _cubit,
        builder: (context, state) {
          final o = state.data;
          if (o == null) {
            if (state.status == LoadStatus.failure) {
              return ErrorView(
                errorKey: state.error ?? 'error_generic',
                onRetry: _cubit.load,
              );
            }
            return const _Skeleton();
          }
          return RefreshIndicator(
            onRefresh: _cubit.load,
            child: _content(context, o),
          );
        },
      ),
    );
  }

  Widget _content(BuildContext context, SubscriptionOverview o) {
    final sub = o.subscription;
    final picked = _picked(o);
    final text = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (sub == null)
          const _NoPlanCard()
        else ...[
          if (!sub.isActive) ...[
            _InactiveBanner(status: sub.effectiveStatus),
            const SizedBox(height: 16),
          ],
          _CurrentPlanCard(sub: sub),
        ],
        const SizedBox(height: 24),
        Text(
          context.tr('sub_plans'),
          style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        for (final p in o.packages) ...[
          _PlanTile(
            package: p,
            selected: p.id == picked?.id,
            current: p.id == sub?.package.id,
            onTap: p.isActive ? () => setState(() => _pickedId = p.id) : null,
          ),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 8),
        if (picked != null) _cta(context, sub, picked),
        if (sub != null && sub.isActive) ...[
          const SizedBox(height: 4),
          TextButton(
            // Nothing to cancel on the free tier.
            onPressed: _cancelling || sub.package.isFree
                ? null
                : () => _cancel(sub),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
              minimumSize: const Size.fromHeight(44),
            ),
            child: _cancelling
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(context.tr('sub_cancel')),
          ),
        ],
      ],
    );
  }

  Widget _cta(BuildContext context, Subscription? sub, Package picked) {
    final isCurrent = sub != null && picked.id == sub.package.id;
    if (isCurrent && sub.isActive) {
      return FilledButton(
        onPressed: null,
        style: FilledButton.styleFrom(
          shape: const StadiumBorder(),
          minimumSize: const Size.fromHeight(50),
        ),
        child: Text(context.tr('sub_your_plan')),
      );
    }
    final String label;
    if (isCurrent) {
      label = trArgs(context, 'sub_renew', {'name': picked.name});
    } else if (sub == null) {
      label = trArgs(context, 'sub_get', {'name': picked.name});
    } else if (picked.price > sub.package.price) {
      label = trArgs(context, 'sub_upgrade_to', {'name': picked.name});
    } else {
      label = trArgs(context, 'sub_switch_to', {'name': picked.name});
    }
    return AppButton(label: label, onPressed: () => _changePlan(picked));
  }
}

class _CurrentPlanCard extends StatelessWidget {
  const _CurrentPlanCard({required this.sub});

  final Subscription sub;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final hint = Theme.of(context).hintColor;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final active = sub.isActive;
    final expiry = sub.expiresAt == null
        ? context.tr('sub_no_expiry')
        : trArgs(context, active ? 'sub_expires_on' : 'sub_expired_on', {
            'date': formatDate(context, sub.expiresAt!),
          });

    return OutlinedCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr(active ? 'sub_current_plan' : 'sub_last_plan'),
                      style: text.bodySmall?.copyWith(color: hint),
                    ),
                    Text(
                      sub.package.name,
                      style: text.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (sub.package.brief != null)
                      Text(
                        sub.package.brief!,
                        style: text.bodySmall?.copyWith(color: hint),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              StatusPill(status: sub.effectiveStatus),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: dark
                  ? Colors.white.withValues(alpha: 0.06)
                  : AppColors.fieldFill,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.event_outlined,
                  size: 20,
                  color: active ? AppColors.primary : AppColors.danger,
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(expiry, style: text.bodySmall)),
                Text(
                  formatPrice(context, sub.package),
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Opacity(
            opacity: active ? 1 : 0.6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                UsageMeter(
                  icon: Icons.monitor_heart_outlined,
                  label: context.tr('sub_ecg_analyses'),
                  used: sub.usedAnalytics,
                  limit: sub.package.analyticsCount,
                  muted: !active,
                ),
                const SizedBox(height: 14),
                UsageMeter(
                  icon: Icons.image_outlined,
                  label: context.tr('sub_image_analyses'),
                  used: sub.usedImageAnalysis,
                  limit: sub.package.imageAnalysisCount,
                  muted: !active,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InactiveBanner extends StatelessWidget {
  const _InactiveBanner({required this.status});

  final SubscriptionStatus status;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final expired = status == SubscriptionStatus.expired;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: dark
            ? AppColors.danger.withValues(alpha: 0.15)
            : const Color(0xFFFEF2F2),
        border: Border.all(
          color: dark
              ? AppColors.danger.withValues(alpha: 0.4)
              : const Color(0xFFFECACA),
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline_rounded, color: AppColors.danger),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr(
                    expired ? 'sub_expired_title' : 'sub_cancelled_title',
                  ),
                  style: text.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: dark
                        ? const Color(0xFFFCA5A5)
                        : const Color(0xFF991B1B),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  context.tr('sub_renew_body'),
                  style: text.bodySmall?.copyWith(
                    color: dark
                        ? const Color(0xFFFECACA)
                        : const Color(0xFF7F1D1D),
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

class _NoPlanCard extends StatelessWidget {
  const _NoPlanCard();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return OutlinedCard(
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: const CrownIcon(color: AppColors.primary),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('sub_none_title'),
                  style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  context.tr('sub_none_body'),
                  style: text.bodySmall?.copyWith(
                    color: Theme.of(context).hintColor,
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

class _PlanTile extends StatelessWidget {
  const _PlanTile({
    required this.package,
    required this.selected,
    required this.current,
    required this.onTap,
  });

  final Package package;
  final bool selected;
  final bool current;

  /// Null for an inactive package: dimmed preview, not selectable.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final hint = Theme.of(context).hintColor;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final p = package;
    final ecg = p.analyticsCount == null
        ? context.tr('sub_unlimited_ecg')
        : trArgs(context, 'sub_n_ecg', {'n': p.analyticsCount!});
    final images = p.imageAnalysisCount == null
        ? context.tr('sub_unlimited_image')
        : trArgs(context, 'sub_n_image', {'n': p.imageAnalysisCount!});

    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: selected
          ? const BorderSide(color: AppColors.brand, width: 2)
          : BorderSide(
              color: dark ? Colors.white12 : AppColors.fieldBorder,
              width: 1.2,
            ),
    );

    final enabled = onTap != null;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      enabled: enabled,
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: Material(
          color: selected
              ? (dark
                    ? AppColors.brand.withValues(alpha: 0.12)
                    : const Color(0xFFF2F6FF))
              : Theme.of(context).colorScheme.surface,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Icon(
                          selected
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_off_rounded,
                          color: selected ? AppColors.brand : hint,
                          size: 22,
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
                                  p.name,
                                  style: text.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (current)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary.withValues(
                                        alpha: dark ? 0.3 : 0.1,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      context.tr('sub_current_tag'),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: dark
                                            ? const Color(0xFF9DBBFF)
                                            : AppColors.primary,
                                      ),
                                    ),
                                  ),
                                if (!enabled)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: hint.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      context.tr('sub_unavailable'),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: hint,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            if (p.brief != null)
                              Text(
                                p.brief!,
                                style: text.bodySmall?.copyWith(color: hint),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        formatPrice(context, p),
                        style: text.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 34),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Feature(label: ecg),
                        const SizedBox(height: 4),
                        _Feature(label: images),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Icon(Icons.check_rounded, size: 16, color: AppColors.success),
      const SizedBox(width: 8),
      Expanded(
        child: Text(label, style: Theme.of(context).textTheme.bodySmall),
      ),
    ],
  );
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) => const Shimmer(
    child: Padding(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SkeletonBox(height: 250, radius: 18),
          SizedBox(height: 24),
          SkeletonBox(width: 80, height: 20),
          SizedBox(height: 12),
          SkeletonBox(height: 110, radius: 18),
          SizedBox(height: 12),
          SkeletonBox(height: 110, radius: 18),
        ],
      ),
    ),
  );
}
