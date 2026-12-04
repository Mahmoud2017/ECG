import 'package:supabase_flutter/supabase_flutter.dart';

import 'subscription.dart';

class SubscriptionRepository {
  SubscriptionRepository(this._client);

  final SupabaseClient _client;

  Future<SubscriptionOverview> fetch() async {
    final userId = _client.auth.currentUser!.id;
    final results = await Future.wait([
      // Inactive packages are listed too: shown dimmed as a preview, not selectable.
      _client.from('packages').select().order('sort_order', ascending: true),
      // Latest first, so a renewed plan wins over the expired row before it.
      _client
          .from('subscriptions')
          .select('*, package:packages(*)')
          .eq('profile_id', userId)
          .order('started_at', ascending: false)
          .limit(1)
          .maybeSingle(),
    ]);
    final packages = (results[0] as List)
        .cast<Map<String, dynamic>>()
        .map(Package.fromJson)
        .toList();
    final row = results[1] as Map<String, dynamic>?;
    return SubscriptionOverview(
      subscription: row == null ? null : Subscription.fromJson(row),
      packages: packages,
    );
  }

  /// Ends the plan. Throws if row-level security does not let the doctor update it.
  Future<void> cancel(String subscriptionId) async {
    final updated = await _client
        .from('subscriptions')
        .update({'status': 'cancelled'})
        .eq('id', subscriptionId)
        .select('id');
    if ((updated as List).isEmpty) {
      throw const PostgrestException(message: 'Subscription not updated');
    }
  }
}
