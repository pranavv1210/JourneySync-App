enum SubscriptionPlan { free, pro }

enum EntitlementSource { serverVerified, unavailable }

enum PurchaseState { idle, loading, success, cancelled, failure, unavailable }

class SubscriptionStatus {
  const SubscriptionStatus({
    required this.plan,
    required this.source,
    required this.purchaseState,
    this.renewsAt,
    this.message,
  });

  const SubscriptionStatus.billingUnavailable()
    : plan = SubscriptionPlan.free,
      source = EntitlementSource.unavailable,
      purchaseState = PurchaseState.unavailable,
      renewsAt = null,
      message =
          'Google Play Billing and server entitlement verification are not configured yet.';

  final SubscriptionPlan plan;
  final EntitlementSource source;
  final PurchaseState purchaseState;
  final DateTime? renewsAt;
  final String? message;

  bool get isPro =>
      plan == SubscriptionPlan.pro &&
      source == EntitlementSource.serverVerified;
}
