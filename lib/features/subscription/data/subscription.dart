import 'package:equatable/equatable.dart';

/// A row of `packages`. A null count means unlimited.
class Package extends Equatable {
  const Package({
    required this.id,
    required this.code,
    required this.name,
    this.brief,
    required this.price,
    required this.currency,
    this.analyticsCount,
    this.imageAnalysisCount,
    this.isActive = true,
  });

  final String id;

  /// `packages.is_active`: false = shown as a preview only, can't be picked.
  final bool isActive;
  final String code;
  final String name;
  final String? brief;
  final double price;
  final String currency;
  final int? analyticsCount;
  final int? imageAnalysisCount;

  bool get isFree => price == 0;

  factory Package.fromJson(Map<String, dynamic> json) => Package(
    id: json['id'] as String,
    code: json['code'] as String? ?? '',
    name: json['name'] as String? ?? '',
    brief: json['brief'] as String?,
    price: (json['price'] as num?)?.toDouble() ?? 0,
    currency: json['currency'] as String? ?? 'USD',
    analyticsCount: json['analytics_count'] as int?,
    imageAnalysisCount: json['image_analysis_count'] as int?,
    isActive: json['is_active'] as bool? ?? true,
  );

  @override
  List<Object?> get props => [
    id,
    code,
    name,
    brief,
    price,
    currency,
    analyticsCount,
    imageAnalysisCount,
    isActive,
  ];
}

enum SubscriptionStatus { active, cancelled, expired }

/// A row of `subscriptions` with its package.
class Subscription extends Equatable {
  const Subscription({
    required this.id,
    required this.package,
    required this.status,
    required this.startedAt,
    this.expiresAt,
    required this.usedAnalytics,
    required this.usedImageAnalysis,
  });

  final String id;
  final Package package;
  final SubscriptionStatus status;
  final DateTime startedAt;
  final DateTime? expiresAt;
  final int usedAnalytics;
  final int usedImageAnalysis;

  /// An `active` row past its `expires_at` is shown as expired.
  SubscriptionStatus get effectiveStatus =>
      status == SubscriptionStatus.active &&
          expiresAt != null &&
          expiresAt!.isBefore(DateTime.now())
      ? SubscriptionStatus.expired
      : status;

  bool get isActive => effectiveStatus == SubscriptionStatus.active;

  factory Subscription.fromJson(Map<String, dynamic> json) => Subscription(
    id: json['id'] as String,
    package: Package.fromJson(json['package'] as Map<String, dynamic>),
    status: SubscriptionStatus.values.firstWhere(
      (s) => s.name == json['status'],
      orElse: () => SubscriptionStatus.expired,
    ),
    startedAt: DateTime.parse(json['started_at'] as String).toLocal(),
    expiresAt: json['expires_at'] == null
        ? null
        : DateTime.parse(json['expires_at'] as String).toLocal(),
    usedAnalytics: json['used_analytics'] as int? ?? 0,
    usedImageAnalysis: json['used_image_analysis'] as int? ?? 0,
  );

  @override
  List<Object?> get props => [
    id,
    package,
    status,
    startedAt,
    expiresAt,
    usedAnalytics,
    usedImageAnalysis,
  ];
}

/// What the subscription screens show: the doctor's latest subscription (if any) and the plans on offer.
class SubscriptionOverview extends Equatable {
  const SubscriptionOverview({this.subscription, required this.packages});

  final Subscription? subscription;
  final List<Package> packages;

  @override
  List<Object?> get props => [subscription, packages];
}
