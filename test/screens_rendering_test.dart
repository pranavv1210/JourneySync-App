import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:journeysync/services/app_config.dart';
import 'package:journeysync/screens/login_screen.dart';
import 'package:journeysync/screens/home_screen.dart';
import 'package:journeysync/screens/profile_screen.dart';
import 'package:journeysync/screens/ride_mode_settings_screen.dart';
import 'package:journeysync/screens/active_ride_settings_screen.dart';
import 'package:journeysync/screens/activity_detail_screen.dart';
import 'package:journeysync/widgets/ride_map_thumbnail.dart';
import 'package:journeysync/screens/location_permissions_setup_screen.dart';
import 'package:journeysync/screens/create_account_screen.dart';
import 'package:journeysync/screens/explore_solo_screen.dart';
import 'package:journeysync/screens/plan_together_screen.dart';
import 'package:journeysync/screens/setup_error_screen.dart';
import 'package:journeysync/screens/sign_in_screen.dart';
import 'package:journeysync/screens/splash_screen.dart';
import 'package:journeysync/widgets/brand_signature.dart';
import 'package:journeysync/widgets/ride_loading_indicator.dart';
import 'package:journeysync/widgets/journey_bottom_nav.dart';
import 'package:journeysync/widgets/stitch_shell_components.dart';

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
    testWidgets('authentication routes open the in-app privacy document', (
      tester,
    ) async {
      for (final screen in [const LoginScreen(), const SignInScreen()]) {
        await tester.pumpWidget(MaterialApp(home: screen));
        await tester.pumpAndSettle();
        final privacy = find.text('Privacy Policy');
        await tester.ensureVisible(privacy);
        await tester.tap(privacy);
        await tester.pumpAndSettle();
        expect(find.text('Location & Activity Data'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
    });

    testWidgets(
      'Stitch profile identity, actions and segments fit a compact phone',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        SharedPreferences.setMockInitialValues({'userName': 'Test Rider'});

        await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
        await tester.pumpAndSettle();

        expect(find.byType(StitchShellHeader), findsOneWidget);
        expect(find.text('Test Rider'), findsOneWidget);
        expect(find.text('Edit profile'), findsOneWidget);
        expect(find.text('Share profile'), findsOneWidget);
        expect(find.text('Total distance'), findsOneWidget);

        await tester.tap(find.widgetWithText(Tab, 'Activities'));
        await tester.pumpAndSettle();
        expect(find.text('Riding patterns'), findsOneWidget);
        expect(find.text('Ride history'), findsOneWidget);
        expect(tester.takeException(), isNull);
        SharedPreferences.setMockInitialValues({});
      },
    );

    testWidgets('supplied onboarding screens render their Stitch contracts', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: SplashScreen(initializationFuture: Completer<void>().future),
        ),
      );
      expect(find.text('Syncing ride telemetry'), findsOneWidget);
      expect(
        find.text('Activity tracking & group ride coordination'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(milliseconds: 1401));

      await tester.pumpWidget(
        const MaterialApp(
          home: SetupErrorScreen(errorMessage: 'network unavailable'),
        ),
      );
      expect(find.text('Unable to initialize'), findsOneWidget);
      expect(find.text('INIT-CONN-01'), findsOneWidget);
      expect(find.text('Retry initialization'), findsOneWidget);
      expect(find.text('Contact support'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const MaterialApp(home: SignInScreen()));
      expect(find.text('Sign in to JourneySync'), findsOneWidget);
      expect(find.text('Sign in with Google'), findsOneWidget);
      expect(
        find.text('No password required · Protected by Google Auth'),
        findsOneWidget,
      );
      expect(find.text('Terms of Service'), findsOneWidget);
      expect(find.text('Privacy Policy'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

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
      expect(
        find.text('Track every mile. Ride together safely.'),
        findsOneWidget,
      );
      expect(find.text('Continue with Phone'), findsNothing);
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

    testWidgets('activity detail never builds a map for a hidden route', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        const MaterialApp(
          home: ActivityDetailScreen(
            activity: {
              'ride_id': 'test-private-route',
              'title': 'A morning ride',
              'rider_name': 'Test rider',
              'end_location': 'Private destination',
              'show_route': false,
            },
          ),
        ),
      );
      expect(find.text('A morning ride'), findsOneWidget);
      expect(find.byType(RideMapThumbnail), findsNothing);
      expect(find.text('Private destination'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('active ride settings returns before toggling recording', (
      tester,
    ) async {
      var toggles = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder:
                (context) => TextButton(
                  onPressed:
                      () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder:
                              (_) => ActiveRideSettingsScreen(
                                rideId: 'test-ride',
                                paused: true,
                                onTogglePause: () => toggles++,
                              ),
                        ),
                      ),
                  child: const Text('Open settings'),
                ),
          ),
        ),
      );
      await tester.tap(find.text('Open settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Resume recording'));
      await tester.pumpAndSettle();
      expect(toggles, 1);
      expect(find.text('Open settings'), findsOneWidget);
    });

    testWidgets('permission setup recovers if the platform request fails', (
      tester,
    ) async {
      const channel = MethodChannel('flutter.baseflow.com/geolocator');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        throw PlatformException(code: 'permission-unavailable');
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await tester.pumpWidget(
        const MaterialApp(home: LocationPermissionsSetupScreen()),
      );
      final finish = find.text('Enable location & finish');
      await tester.ensureVisible(finish);
      await tester.tap(finish);
      await tester.pumpAndSettle();
      expect(finish, findsOneWidget);
      expect(find.textContaining('Could not open permissions'), findsOneWidget);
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
