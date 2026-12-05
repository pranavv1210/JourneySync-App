import '../models/subscription_status.dart';

abstract interface class SubscriptionGateway {
  Future<SubscriptionStatus> fetchStatus();
  Future<SubscriptionStatus> purchasePro();
  Future<SubscriptionStatus> restorePurchases();
  Future<void> manageSubscription();
}

class BillingUnavailableException implements Exception {
  const BillingUnavailableException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Safe subscription boundary used until Play Billing and server-side
/// entitlement verification are configured. It never grants a local Pro flag.
class SubscriptionService implements SubscriptionGateway {
  const SubscriptionService();

  static const String unavailableMessage =
      'Subscriptions are not available in this build. Core riding and safety features remain free.';

  @override
  Future<SubscriptionStatus> fetchStatus() async {
    return const SubscriptionStatus.billingUnavailable();
  }

  @override
  Future<void> manageSubscription() async {
    throw const BillingUnavailableException(unavailableMessage);
  }

  @override
  Future<SubscriptionStatus> purchasePro() async {
    throw const BillingUnavailableException(unavailableMessage);
  }

  @override
  Future<SubscriptionStatus> restorePurchases() async {
    throw const BillingUnavailableException(unavailableMessage);
  }
}
