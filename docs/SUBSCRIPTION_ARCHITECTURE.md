# JourneySync subscription architecture

## Current integration status

Google Play Billing is **not configured**. No billing dependency, Play Console product identifier, purchase-token validation endpoint, or verified entitlement table was present during Phase B.1. Purchase, manage, and restore rows therefore remain visibly unavailable. The app does not simulate purchase success and does not persist a fake Pro flag.

## Implemented boundary

- `SubscriptionGateway` defines status, purchase, restore, and management operations.
- `SubscriptionService` is the current billing-unavailable implementation.
- `SubscriptionStatus.isPro` requires both the Pro plan and `EntitlementSource.serverVerified`.
- `PurchaseState` represents idle, loading, success, cancellation, failure, and unavailable states for a future provider implementation.
- The UI treats JourneySync Free as the current plan until a trusted server response proves otherwise.

## Required production integration

1. Configure a JourneySync Pro subscription in Google Play Console.
2. Add an Android-supported billing client/provider.
3. Send purchase tokens to a protected backend function.
4. Validate product, package, purchase state, acknowledgement, expiry, cancellation, and account ownership server-side with the Google Play Developer API.
5. Store only server-derived entitlement state with explicit user ownership and RLS.
6. Make the client fetch trusted status; do not trust a client boolean or purchase callback alone.
7. Implement acknowledgement, restoration, cancellation, grace period, account hold, expiry, and refund handling.
8. Add purchase-state UI tests and Play license-tester device acceptance.

## Product boundary

Free retains solo recording, essential route planning/history/group rides, SOS and safety, basic sharing, Profile, and Garage. Proposed Pro benefits are limited to future advanced analytics, historical comparisons, enhanced insights/summaries, and premium share templates. The UI labels these as coming soon and does not promise delivery dates or pricing.
