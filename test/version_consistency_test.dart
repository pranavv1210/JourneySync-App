import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:journeysync/services/app_version.dart';

void main() {
  test('pubspec is the authoritative application version', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(
      r'^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$',
      multiLine: true,
    ).firstMatch(pubspec);

    expect(match, isNotNull);
    expect(AppVersion.version, match!.group(1));
    expect(AppVersion.build, match.group(2));
  });

  test('landing and geocoding metadata use the pubspec version', () {
    final version = AppVersion.version;
    final siteContent =
        File('landing/src/data/site-content.ts').readAsStringSync();
    final geocoding =
        File('lib/services/geocoding_service.dart').readAsStringSync();

    expect(siteContent, contains("export const appVersion = 'v$version';"));
    expect(
      siteContent,
      contains(r'`/journeysync.apk?v=${appVersion.slice(1)}`'),
    );
    expect(geocoding, contains('JourneySync/$version ('));
  });
}
