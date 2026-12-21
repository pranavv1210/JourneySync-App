import 'package:supabase_flutter/supabase_flutter.dart';

class SocialService {
  SocialService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<String> _currentProfileId() async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('Authentication required.');
    final row =
        await _client
            .from('profiles')
            .select('id')
            .eq('auth_user_id', user.id)
            .maybeSingle();
    final id = (row?['id'] ?? '').toString().trim();
    if (id.isEmpty) throw StateError('Rider profile is unavailable.');
    return id;
  }

  Future<List<Map<String, dynamic>>> fetchActivityFeed({int limit = 30}) async {
    if (_client.auth.currentUser == null) {
      throw StateError('Authentication required.');
    }
    final result = await _client.rpc(
      'js_activity_feed',
      params: {'feed_limit': limit.clamp(1, 100)},
    );
    return (result as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .map(
          (ride) =>
              ride['show_route'] == true ? ride : {...ride, 'end_location': ''},
        )
        .toList(growable: false);
  }

  Future<({int reactions, int comments, bool reacted})> fetchActivitySocial(
    String rideId,
  ) async {
    final profileId = await _currentProfileId();
    final reactions = await _client
        .from('activity_reactions')
        .select('profile_id')
        .eq('ride_id', rideId);
    final comments = await _client
        .from('activity_comments')
        .select('id')
        .eq('ride_id', rideId);
    final reactionRows = List<Map<String, dynamic>>.from(reactions);
    return (
      reactions: reactionRows.length,
      comments: List<Map<String, dynamic>>.from(comments).length,
      reacted: reactionRows.any((row) => row['profile_id'] == profileId),
    );
  }

  Future<bool> toggleActivityReaction(String rideId) async {
    final profileId = await _currentProfileId();
    final existing =
        await _client
            .from('activity_reactions')
            .select('ride_id')
            .eq('ride_id', rideId)
            .eq('profile_id', profileId)
            .maybeSingle();
    if (existing != null) {
      await _client
          .from('activity_reactions')
          .delete()
          .eq('ride_id', rideId)
          .eq('profile_id', profileId);
      return false;
    }
    await _client.from('activity_reactions').insert({
      'ride_id': rideId,
      'profile_id': profileId,
    });
    return true;
  }

  Future<List<Map<String, dynamic>>> fetchActivityComments(
    String rideId,
  ) async {
    final rows = await _client
        .from('activity_comments')
        .select('id,body,created_at,profile_id,profiles(name,avatar_url)')
        .eq('ride_id', rideId)
        .order('created_at');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> addActivityComment(String rideId, String body) async {
    final text = body.trim();
    if (text.isEmpty) throw ArgumentError('Write a comment first.');
    if (text.runes.length > 500) {
      throw ArgumentError('Comments can contain up to 500 characters.');
    }
    await _client.from('activity_comments').insert({
      'ride_id': rideId,
      'profile_id': await _currentProfileId(),
      'body': text,
    });
  }

  Future<bool> isFollowing(String riderId) async {
    final me = await _currentProfileId();
    final row =
        await _client
            .from('rider_follows')
            .select('followed_id')
            .eq('follower_id', me)
            .eq('followed_id', riderId)
            .maybeSingle();
    return row != null;
  }

  Future<({int followers, int following})> fetchMyFollowCounts(
    String profileId,
  ) async {
    final current = await _currentProfileId();
    if (current != profileId) throw StateError('Rider profile has changed.');
    final counts = await Future.wait([
      _client.from('rider_follows').count().eq('followed_id', current),
      _client.from('rider_follows').count().eq('follower_id', current),
    ]);
    return (followers: counts[0], following: counts[1]);
  }

  Future<bool> toggleFollow(String riderId) async {
    final me = await _currentProfileId();
    if (me == riderId) throw StateError('You cannot follow yourself.');
    final following = await isFollowing(riderId);
    if (following) {
      await _client
          .from('rider_follows')
          .delete()
          .eq('follower_id', me)
          .eq('followed_id', riderId);
      return false;
    }
    await _client.from('rider_follows').insert({
      'follower_id': me,
      'followed_id': riderId,
    });
    return true;
  }

  Future<Map<String, dynamic>?> fetchPublicRider(String riderId) async {
    final rows = await fetchActivityFeed(limit: 100);
    final rides = rows.where((row) => row['rider_id'] == riderId).toList();
    if (rides.isEmpty) return null;
    final first = rides.first;
    return {
      'id': riderId,
      'name': first['rider_name'],
      'avatar_url': first['rider_avatar_url'],
      'rides': rides,
    };
  }

  Future<void> reportRider(String riderId, String reason) async {
    await _client.from('content_reports').insert({
      'reporter_id': await _currentProfileId(),
      'target_profile_id': riderId,
      'reason': reason.trim(),
    });
  }

  Future<List<Map<String, dynamic>>> fetchModerationReports() async {
    final rows = await _client
        .from('content_reports')
        .select('id,ride_id,target_profile_id,reason,status,created_at')
        .eq('status', 'pending')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> moderateReport(String reportId, String status) async {
    await _client.rpc(
      'js_moderate_report',
      params: {'report_id': reportId, 'decision': status},
    );
  }

  Future<Map<String, dynamic>?> fetchMyPrivacySettings() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    final profile =
        await _client
            .from('profiles')
            .select('id')
            .eq('auth_user_id', user.id)
            .maybeSingle();
    if (profile == null) return null;
    final profileId = profile['id'];
    final settings =
        await _client
            .from('activity_privacy_settings')
            .select('profile_id,activity_visibility,show_route,updated_at')
            .eq('profile_id', profileId)
            .maybeSingle();
    return settings ??
        <String, dynamic>{
          'profile_id': profileId,
          'activity_visibility': 'private',
          'show_route': false,
        };
  }

  Future<void> saveMyPrivacySettings({
    required bool publicActivities,
    required bool showRoute,
  }) async {
    final settings = await fetchMyPrivacySettings();
    final profileId = settings?['profile_id'];
    if (profileId == null) throw StateError('Rider profile is unavailable.');
    await _client.from('activity_privacy_settings').upsert({
      'profile_id': profileId,
      'activity_visibility': publicActivities ? 'public' : 'private',
      'show_route': publicActivities && showRoute,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<Map<String, dynamic>> fetchAdminMetrics() async {
    final result = await _client.rpc('js_admin_overview_metrics');
    return Map<String, dynamic>.from(result as Map);
  }
}
