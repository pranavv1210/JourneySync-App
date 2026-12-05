import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:journeysync/screens/login_screen.dart';
import 'package:journeysync/theme/app_theme.dart';
import 'package:journeysync/widgets/app_section_header.dart';
import 'package:journeysync/widgets/journey_screen.dart';
import 'package:journeysync/widgets/premium/glass_card.dart';

void main() {
  group('Phase B visual foundation', () {
    test('application theme is dark only', () {
      final theme = AppTheme.dark;

      expect(theme.brightness, Brightness.dark);
      expect(theme.scaffoldBackgroundColor, AppColors.background);
      expect(AppColors.background.computeLuminance(), lessThan(0.02));
      expect(AppColors.surface.computeLuminance(), lessThan(0.03));
    });

    testWidgets('standard content surfaces are opaque and do not blur', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: GlassCard(child: Text('Ride details'))),
        ),
      );

      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.text('Ride details'), findsOneWidget);
    });

    testWidgets('section headings preserve authored sentence case', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: AppSectionHeader(label: 'Upcoming rides')),
        ),
      );

      expect(find.text('Upcoming rides'), findsOneWidget);
      expect(find.text('UPCOMING RIDES'), findsNothing);
    });

    testWidgets('screen headers show supplied context by default', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: JourneyHeader(
              eyebrow: 'Ride planning',
              title: 'Create ride',
              subtitle: 'Choose a destination and motorcycle.',
            ),
          ),
        ),
      );

      expect(find.text('Ride planning'), findsOneWidget);
      expect(find.text('Create ride'), findsOneWidget);
      expect(find.text('Choose a destination and motorcycle.'), findsOneWidget);
    });

    for (final size in const [Size(320, 700), Size(900, 900)]) {
      testWidgets('welcome remains usable at ${size.width.toInt()} px', (
        tester,
      ) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(theme: AppTheme.dark, home: const LoginScreen()),
        );

        expect(find.text('Continue with Google'), findsOneWidget);
        expect(find.text('Create rider profile'), findsOneWidget);
        expect(find.text('Continue with Phone'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
