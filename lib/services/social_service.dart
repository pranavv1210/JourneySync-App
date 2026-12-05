import 'package:supabase_flutter/supabase_flutter.dart';

class SocialService {
  SocialService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<List<Map<String, dynamic>>> fetchActivityFeed({int limit = 30}) async {
    final result = await _client.rpc(
      'js_activity_feed',
      params: {'feed_limit': limit},
    );
    return (result as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .toList(growable: false);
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
