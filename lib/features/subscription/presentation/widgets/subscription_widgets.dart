import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/subscription.dart';

/// `{key}` placeholders in a translated string.
String trArgs(BuildContext context, String key, Map<String, Object> args) {
  var s = context.tr(key);
  args.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
  return s;
}

String formatPrice(BuildContext context, Package p) {
  if (p.isFree) return context.tr('sub_free');
  final locale = Localizations.localeOf(context).languageCode;
  return NumberFormat.simpleCurrency(
    locale: locale,
    name: p.currency,
  ).format(p.price);
}

String formatDate(BuildContext context, DateTime d) =>
    DateFormat.yMMMd(Localizations.localeOf(context).languageCode).format(d);

/// Small coloured pill for a subscription status.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.status});

  final SubscriptionStatus status;

  @override
  Widget build(BuildContext context) {
    final (color, key) = switch (status) {
      SubscriptionStatus.active => (
        const Color(0xFF15803D),
        'sub_status_active',
      ),
      SubscriptionStatus.cancelled => (
        const Color(0xFF5B6475),
        'sub_status_cancelled',
      ),
      SubscriptionStatus.expired => (
        const Color(0xFFB91C1C),
        'sub_status_expired',
      ),
    };
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: dark ? 0.25 : 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        context.tr(key),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: dark ? Color.lerp(color, Colors.white, 0.55) : color,
        ),
      ),
    );
  }
}

/// "ECG analyses — 34 of 200" with a progress bar. A null [limit] means unlimited.
class UsageMeter extends StatelessWidget {
  const UsageMeter({
    super.key,
    required this.icon,
    required this.label,
    required this.used,
    required this.limit,
    this.muted = false,
    this.compact = false,
  });

  final IconData icon;
  final String label;
  final int used;
  final int? limit;
  final bool muted;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final hint = Theme.of(context).hintColor;
    final unlimited = limit == null;
    final fraction = unlimited || limit == 0
        ? 0.0
        : (used / limit!).clamp(0.0, 1.0);
    final nearlyOut = !unlimited && fraction >= 0.8;
    final barColor = muted
        ? hint
        : (nearlyOut ? AppColors.warning : AppColors.brand);
    final left = unlimited ? null : (limit! - used).clamp(0, limit!);
    final dark = Theme.of(context).brightness == Brightness.dark;

    final countText = unlimited
        ? trArgs(context, 'sub_used_unlimited', {'used': used})
        : trArgs(context, 'sub_of', {'used': used, 'limit': limit!});

    return Semantics(
      label: '$label: $countText',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (!compact) ...[
                Icon(icon, size: 18, color: muted ? hint : AppColors.primary),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  label,
                  style: (compact ? text.bodySmall : text.bodyMedium)?.copyWith(
                    fontWeight: compact ? null : FontWeight.w500,
                    color: compact ? hint : null,
                  ),
                ),
              ),
              Text(
                countText,
                style: (compact ? text.bodySmall : text.bodyMedium)?.copyWith(
                  color: hint,
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 6 : 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: unlimited ? 1 : fraction,
              minHeight: compact ? 6 : 8,
              color: unlimited ? barColor.withValues(alpha: 0.35) : barColor,
              backgroundColor: dark ? Colors.white12 : const Color(0xFFE8EDF5),
            ),
          ),
          if (nearlyOut && !muted && !compact) ...[
            const SizedBox(height: 6),
            Text(
              trArgs(context, 'sub_left', {'n': left!}),
              style: text.bodySmall?.copyWith(
                color: dark ? const Color(0xFFFBBF24) : const Color(0xFF92400E),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
