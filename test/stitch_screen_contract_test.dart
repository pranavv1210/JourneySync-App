import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('all 43 supplied mobile Stitch screens remain in the design source', () {
    final root = Directory('design/stitch_journeysync_mobile_redesign');
    final mobile =
        root
            .listSync()
            .whereType<Directory>()
            .where(
              (directory) => RegExp(r'^\d+\.').hasMatch(
                directory.uri.pathSegments.lastWhere((part) => part.isNotEmpty),
              ),
            )
            .toList();
    expect(mobile, hasLength(43));
    for (final directory in mobile) {
      final html = File('${directory.path}/code.html');
      expect(html.existsSync(), isTrue, reason: directory.path);
      expect(html.readAsStringSync(), isNotEmpty, reason: html.path);
    }
  });

  test('production screens expose the supplied primary actions', () {
    const contracts = <String, List<String>>{
      'lib/screens/setup_error_screen.dart': [
        'Retry initialization',
        'Contact support',
      ],
      'lib/screens/sign_in_screen.dart': ['Sign in with Google'],
      'lib/screens/explore_solo_screen.dart': ['Start solo navigation'],
      'lib/screens/home_screen.dart': [
        'This week',
        'Upcoming group ride',
        'Recent activity',
        'Record ride',
      ],
      'lib/screens/explore_screen.dart': ['Popular routes nearby'],
      'lib/screens/create_ride_screen.dart': ['Create group ride'],
      'lib/screens/plan_together_screen.dart': ['Finalize & open lobby'],
      'lib/screens/ride_lobby_screen.dart': [
        'Start group ride',
        'Message all riders',
      ],
      'lib/screens/ride_now_screen.dart': [
        'Select ride type',
        'Readiness',
        'Solo ride',
        'Group ride',
        'Start recording',
      ],
      'lib/screens/active_ride_settings_screen.dart': [
        'Pause recording',
        'End & leave group ride',
      ],
      'lib/screens/ride_mode_screen.dart': [
        'Send SOS alert to group',
        'Call emergency services',
        'Cancel and return to ride',
      ],
      'lib/screens/ride_summary_screen.dart': [
        'Save & publish activity',
        'Share ride card',
      ],
      'lib/screens/my_rides_screen.dart': [
        'Upcoming',
        'Hosted',
        'Completed',
        'Open lobby',
        'Manage ride',
      ],
      'lib/screens/notification_center_screen.dart': ['Decline', 'Accept'],
      'lib/screens/profile_screen.dart': ['Edit profile', 'Share profile'],
      'lib/screens/edit_profile_screen.dart': [
        'Change profile photo',
        'Save changes',
      ],
      'lib/screens/location_permissions_setup_screen.dart': [
        'Allow',
        'Enable location & finish',
      ],
      'lib/screens/rider_public_profile_screen.dart': [
        'Follow',
        'Invite to ride',
      ],
      'lib/screens/group_ride_details_screen.dart': [
        'Join ride',
        'Open ride status',
      ],
      'lib/screens/join_request_status_screen.dart': ['Withdraw request'],
      'lib/screens/sos_incident_status_screen.dart': [
        'Call emergency services',
        'Mark incident resolved',
      ],
    };

    for (final entry in contracts.entries) {
      final source = File(entry.key).readAsStringSync();
      for (final label in entry.value) {
        expect(source, contains(label), reason: '${entry.key}: $label');
      }
    }
  });

  test('screen actions do not contain permanently null callbacks', () {
    final sources = Directory('lib/screens')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));
    for (final file in sources) {
      final source = file.readAsStringSync();
      expect(source, isNot(contains('onPressed: null')), reason: file.path);
      expect(source, isNot(contains('onTap: null')), reason: file.path);
    }
  });
}
