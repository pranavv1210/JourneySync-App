import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:journeysync/models/subscription_status.dart';
import 'package:journeysync/screens/subscription_screen.dart';
import 'package:journeysync/services/subscription_service.dart';
import 'package:journeysync/theme/app_theme.dart';

void main() {
  test('billing-unavailable status never grants Pro', () async {
    const service = SubscriptionService();
    final status = await service.fetchStatus();

    expect(status.plan, SubscriptionPlan.free);
    expect(status.source, EntitlementSource.unavailable);
    expect(status.purchaseState, PurchaseState.unavailable);
    expect(status.isPro, isFalse);
  });

  test('Pro requires server-verified entitlement', () {
    const unverified = SubscriptionStatus(
      plan: SubscriptionPlan.pro,
      source: EntitlementSource.unavailable,
      purchaseState: PurchaseState.idle,
    );
    const verified = SubscriptionStatus(
      plan: SubscriptionPlan.pro,
      source: EntitlementSource.serverVerified,
      purchaseState: PurchaseState.success,
    );

    expect(unverified.isPro, isFalse);
    expect(verified.isPro, isTrue);
  });

  test('purchase and restore fail honestly while billing is absent', () async {
    const service = SubscriptionService();

    expect(service.purchasePro, throwsA(isA<BillingUnavailableException>()));
    expect(
      service.restorePurchases,
      throwsA(isA<BillingUnavailableException>()),
    );
  });

  testWidgets('subscription overview renders honest unavailable state', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        themeMode: ThemeMode.dark,
        home: const SubscriptionScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('JourneySync plans'), findsOneWidget);
    expect(find.text('JourneySync Free'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('JourneySync Pro'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(find.text('JourneySync Pro'), findsOneWidget);
    expect(find.text('Coming soon'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Restore purchases'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(find.text('Restore purchases'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
