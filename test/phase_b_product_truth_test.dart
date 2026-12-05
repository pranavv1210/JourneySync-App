import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String source(String path) => File(path).readAsStringSync();

  group('Phase B product truth', () {
    test('ride history does not expose a fabricated route replay', () {
      final history = source('lib/screens/ride_history_screen.dart');
      expect(history, isNot(contains('Replay Route')));
      expect(history, isNot(contains('Simulated Animated Map Replay')));
    });

    test('nearby essentials never substitutes a different city', () {
      final essentials = source('lib/screens/nearby_essentials_screen.dart');
      expect(essentials, isNot(contains('12.9716')));
      expect(essentials, contains('Location is required'));
    });

    test('production map surfaces do not substitute Bengaluru or India', () {
      for (final path in [
        'lib/screens/map_screen.dart',
        'lib/screens/create_ride_screen.dart',
        'lib/screens/ride_lobby_screen.dart',
        'lib/screens/sos_alert_screen.dart',
        'lib/widgets/ride_flow_map_preview.dart',
      ]) {
        final contents = source(path);
        expect(contents, isNot(contains('20.5937')), reason: path);
        expect(contents, isNot(contains('12.9716')), reason: path);
        expect(contents, isNot(contains('77.5946')), reason: path);
      }
    });

    test('Explore contains no fictional destination catalog', () {
      final explore = source('lib/screens/explore_screen.dart');
      expect(explore, isNot(contains('Nandi Hills')));
      expect(explore, isNot(contains('Mysore')));
      expect(explore, contains('Activity feed'));
    });

    test('group gap guidance never instructs a rider to speed up', () {
      final rideMode = source('lib/screens/ride_mode_screen.dart');
      expect(rideMode, isNot(contains('Increase speed')));
      expect(rideMode, contains('Regroup at a safe stop'));
    });

    test('ride creation labels the action it actually performs', () {
      final createRide = source('lib/screens/create_ride_screen.dart');
      expect(createRide, contains("'Create ride'"));
      expect(createRide, isNot(contains("'Go Live'")));
      expect(createRide, isNot(contains('Auto Preview')));
    });
  });
}
