import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:journeysync/screens/ride_lobby_screen.dart';
import 'package:journeysync/screens/ride_mode_screen.dart';
import 'package:journeysync/screens/ride_summary_screen.dart';
import 'package:journeysync/screens/sos_alert_screen.dart';
import 'package:journeysync/services/notification_navigation_service.dart';
import 'package:journeysync/theme/app_theme.dart';
import 'package:journeysync/widgets/journey_screen.dart';

void main() {
  group('Phase A design foundation', () {
    test('uses Gilroy only for branded display and telemetry styles', () {
      expect(AppTypography.displayLarge.fontFamily, AppTypography.fontFamily);
      expect(AppTypography.numeric.fontFamily, AppTypography.fontFamily);
      expect(AppTypography.bodyMedium.fontFamily, isNull);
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
  });

  group('Notification destination routing', () {
    test('requires a ride identifier', () {
      expect(NotificationNavigationService.destinationFor({}), isNull);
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
  });
}
