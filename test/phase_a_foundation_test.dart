import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:journeysync/screens/ride_lobby_screen.dart';
import 'package:journeysync/screens/ride_mode_screen.dart';
import 'package:journeysync/screens/ride_summary_screen.dart';
import 'package:journeysync/screens/sos_alert_screen.dart';
import 'package:journeysync/services/notification_navigation_service.dart';
import 'package:journeysync/services/notification_service.dart';
import 'package:journeysync/services/fuel_service.dart';
import 'package:journeysync/theme/app_theme.dart';
import 'package:journeysync/widgets/journey_screen.dart';

void main() {
  group('Phase A design foundation', () {
    test('uses the supplied families for display, body, and telemetry', () {
      expect(
        AppTypography.displayLarge.fontFamily,
        AppTypography.displayFontFamily,
      );
      expect(AppTypography.numeric.fontFamily, AppTypography.monoFontFamily);
      expect(AppTypography.bodyMedium.fontFamily, AppTypography.bodyFontFamily);
      expect(AppTypography.bodyMedium.fontWeight, FontWeight.w400);
      expect(AppTypography.titleMedium.fontWeight, FontWeight.w600);
    });

    testWidgets('JourneyScreen constrains readable content on wide displays', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(900, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        const MaterialApp(
          home: JourneyScreen(
            scrollable: false,
            child: SizedBox(key: Key('content'), width: double.infinity),
          ),
        ),
      );

      expect(tester.getSize(find.byKey(const Key('content'))).width, 560);
    });

    testWidgets('JourneyScreen uses compact padding on narrow displays', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        const MaterialApp(
          home: JourneyScreen(
            scrollable: false,
            child: SizedBox(
              key: Key('compact-content'),
              width: double.infinity,
            ),
          ),
        ),
      );

      expect(
        tester.getSize(find.byKey(const Key('compact-content'))).width,
        288,
      );
    });
  });

  group('Notification destination routing', () {
    test('requires a ride identifier', () {
      expect(NotificationNavigationService.destinationFor({}), isNull);
      expect(
        NotificationNavigationService.destinationFor({'ride_id': '   '}),
        isNull,
      );
    });

    test('routes safety, live, completed, and invitation events', () {
      expect(
        NotificationNavigationService.destinationFor({
          'ride_id': 'ride-1',
          'category': 'sos',
        }),
        isA<SosAlertScreen>(),
      );
      expect(
        NotificationNavigationService.destinationFor({
          'ride_id': 'ride-1',
          'category': 'ride_started',
        }),
        isA<RideModeScreen>(),
      );
      expect(
        NotificationNavigationService.destinationFor({
          'ride_id': 'ride-1',
          'category': 'ride_ended',
        }),
        isA<RideSummaryScreen>(),
      );
      expect(
        NotificationNavigationService.destinationFor({
          'ride_id': 'ride-1',
          'category': 'invitation',
        }),
        isA<RideLobbyScreen>(),
      );
    });

    test('accepts camel-case ride identifiers and defaults safely', () {
      expect(
        NotificationNavigationService.destinationFor({'rideId': 'ride-2'}),
        isA<RideLobbyScreen>(),
      );
    });

    test('decodes JSON payloads and rejects malformed local payloads', () {
      expect(
        NotificationService.decodePayload(
          '{"ride_id":"ride-1","category":"sos"}',
        ),
        {'ride_id': 'ride-1', 'category': 'sos'},
      );
      expect(NotificationService.decodePayload('not-json'), isNull);
      expect(NotificationService.decodePayload('[]'), isNull);
      expect(NotificationService.decodePayload(''), isNull);
    });

    test('blocks unauthenticated and duplicate notification opens', () {
      expect(
        NotificationNavigationService.canOpen(
          hasSession: false,
          hasNavigator: true,
          hasDestination: true,
          opening: false,
        ),
        isFalse,
      );
      expect(
        NotificationNavigationService.canOpen(
          hasSession: true,
          hasNavigator: true,
          hasDestination: true,
          opening: true,
        ),
        isFalse,
      );
      expect(
        NotificationNavigationService.canOpen(
          hasSession: true,
          hasNavigator: true,
          hasDestination: true,
          opening: false,
        ),
        isTrue,
      );
    });
  });

  group('Honest external data handling', () {
    test(
      'fuel parsing returns empty data for empty or malformed responses',
      () {
        expect(
          FuelService.parseResponse(
            '{"elements":[]}',
            latitude: 12.0,
            longitude: 77.0,
          ),
          isEmpty,
        );
        expect(
          FuelService.parseResponse(
            'not-json',
            latitude: 12.0,
            longitude: 77.0,
          ),
          isEmpty,
        );
      },
    );
  });
}
