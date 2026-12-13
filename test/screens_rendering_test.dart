import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:journeysync/services/app_config.dart';
import 'package:journeysync/screens/login_screen.dart';
import 'package:journeysync/screens/home_screen.dart';
import 'package:journeysync/screens/ride_mode_settings_screen.dart';
import 'package:journeysync/screens/active_ride_settings_screen.dart';
import 'package:journeysync/screens/create_account_screen.dart';
import 'package:journeysync/screens/explore_solo_screen.dart';
import 'package:journeysync/screens/plan_together_screen.dart';
import 'package:journeysync/widgets/brand_signature.dart';
import 'package:journeysync/widgets/premium/premium_button.dart';
import 'package:journeysync/widgets/ride_loading_indicator.dart';
import 'package:journeysync/widgets/journey_bottom_nav.dart';

void main() {
  testWidgets('JourneySync brand signature remains readable on mobile', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: BrandSignature())),
      ),
    );

    expect(find.text('Ride farther.\nTogether.'), findsOneWidget);
    expect(find.text('Crafted with'), findsOneWidget);
    expect(find.text('in Bengaluru, India'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  setUpAll(() async {
    // Initialize standard widget binding mock
    TestWidgetsFlutterBinding.ensureInitialized();

    // Mock shared preferences values
    SharedPreferences.setMockInitialValues({});

    // Initialize dummy Supabase client to support widget instantiation
    // that references Supabase.instance.client.
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      anonKey: AppConfig.supabaseAnonKey,
    );
  });

  group('Screen Rendering Tests', () {
    testWidgets('bottom navigation stays docked on tall phones', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: const Text('Home content'),
            bottomNavigationBar: JourneyBottomNav(
              onCreate: () {},
              destinations: List.generate(
                4,
                (index) => JourneyBottomNavDestination(
                  icon: Icons.home_rounded,
                  label: 'Tab $index',
                  onTap: () {},
                  active: index == 0,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final nav = tester.getRect(find.byType(JourneyBottomNav));
      expect(nav.height, lessThan(120));
      expect(nav.bottom, closeTo(960, 1));
      expect(find.text('Home content'), findsOneWidget);
    });

    testWidgets('LoginScreen renders header, title, and buttons successfully', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: LoginScreen()));

      // Verify that the app name renders
      expect(find.text('JourneySync'), findsOneWidget);

      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.text('Create rider profile'), findsOneWidget);
      expect(find.text('Continue with Phone'), findsNothing);
      expect(find.byType(PremiumButton), findsNWidgets(2));
    });

    testWidgets('HomeScreen renders with skeleton loading or main HUD elements', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

      // HomeScreen has an initial loading block if Supabase fetch is triggered,
      // which shows the branded ride loader.
      // Let's verify either loader or main widgets render safely.
      await tester.pump();

      final loaderFinder = find.byType(RideLoadingIndicator);
      final scaffoldFinder = find.byType(Scaffold);

      expect(scaffoldFinder, findsOneWidget);
      expect(
        loaderFinder.evaluate().isNotEmpty ||
            find.textContaining('Good ').evaluate().isNotEmpty,
        isTrue,
      );
    });

    testWidgets('Ride Mode settings renders diagnostics and safety controls', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(home: RideModeSettingsScreen()),
      );
      await tester.pump();

      expect(find.text('Ride settings'), findsOneWidget);
      expect(find.text('PERMISSION STATUS'), findsOneWidget);
      expect(find.text('Call rejection'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Repeat callers'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Repeat callers'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Automatic shutoff'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Automatic shutoff'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('core setup screens remain usable on a small display', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      for (final screen in const <Widget>[
        CreateAccountScreen(),
        ExploreSoloScreen(),
        PlanTogetherScreen(),
      ]) {
        await tester.pumpWidget(MaterialApp(home: screen));
        await tester.pump();
        expect(find.byType(Scaffold), findsWidgets);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('active ride settings fits a compact phone', (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const MaterialApp(home: ActiveRideSettingsScreen(rideId: 'test-ride')),
      );
      await tester.pump();

      expect(find.text('Pause recording'), findsOneWidget);
      expect(find.text('End & leave group ride'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('rider profile setup follows the supplied Stitch copy', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const MaterialApp(home: CreateAccountScreen()));
      await tester.pump();

      expect(find.text('Step 1 of 2'), findsOneWidget);
      expect(find.text('Set up your rider profile'), findsOneWidget);
      expect(find.text('Display name'), findsOneWidget);
      expect(find.text('Home city (optional)'), findsOneWidget);
      expect(find.text('Continue to JourneySync'), findsOneWidget);
      expect(find.text('New rider'), findsNothing);
      expect(find.text('Create rider profile'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('core setup screens remain usable in landscape', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(800, 400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      for (final screen in const <Widget>[
        ExploreSoloScreen(),
        PlanTogetherScreen(),
      ]) {
        await tester.pumpWidget(MaterialApp(home: screen));
        await tester.pump();
        expect(find.byType(Scrollable), findsWidgets);
        expect(tester.takeException(), isNull);
      }
    });
  });
}
