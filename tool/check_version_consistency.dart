import 'dart:io';

Never _fail(String message) {
  stderr.writeln('Version consistency check failed: $message');
  exit(1);
}

String _read(String path) => File(path).readAsStringSync();

String _capture(String input, RegExp pattern, String label) {
  final match = pattern.firstMatch(input);
  if (match == null) _fail('Could not read $label.');
  return match.group(1)!;
}

void main() {
  final pubspec = _read('pubspec.yaml');
  final version = _capture(
    pubspec,
    RegExp(r'^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$', multiLine: true),
    'pubspec version',
  );
  final build =
      RegExp(
        r'^version:\s*\d+\.\d+\.\d+\+(\d+)\s*$',
        multiLine: true,
      ).firstMatch(pubspec)!.group(1)!;

  final appVersion = _read('lib/services/app_version.dart');
  final appName = _capture(
    appVersion,
    RegExp(r"static const version = '([^']+)';"),
    'AppVersion.version',
  );
  final appBuild = _capture(
    appVersion,
    RegExp(r"static const build = '([^']+)';"),
    'AppVersion.build',
  );
  if (appName != version || appBuild != build) {
    _fail('AppVersion is $appName+$appBuild; pubspec is $version+$build.');
  }

  final geocoding = _read('lib/services/geocoding_service.dart');
  if (!geocoding.contains('JourneySync/$version (')) {
    _fail('The geocoding user-agent is not JourneySync/$version.');
  }

  final siteContent = _read('landing/src/data/site-content.ts');
  if (!siteContent.contains("export const appVersion = 'v$version';")) {
    _fail('The landing version is not v$version.');
  }

  final landingFiles = Directory('landing/src')
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.ts') || file.path.endsWith('.tsx'));
  final hardcodedApkVersions = <String>{};
  final apkPattern = RegExp(r'journeysync\.apk\?v=(\d+\.\d+\.\d+)');
  for (final file in landingFiles) {
    for (final match in apkPattern.allMatches(file.readAsStringSync())) {
      hardcodedApkVersions.add(match.group(1)!);
    }
  }
  if (hardcodedApkVersions.isNotEmpty) {
    _fail('Hardcoded landing APK versions found: $hardcodedApkVersions.');
  }

  stdout.writeln('Version consistency verified: $version+$build.');
}
