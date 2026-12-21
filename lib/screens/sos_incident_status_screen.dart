import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../coordinators/realtime_coordinator.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/app_error_state.dart';
import '../widgets/journey_screen.dart';
import '../widgets/premium/glass_card.dart';
import '../widgets/ride_loading_indicator.dart';

class SosIncidentStatusScreen extends StatefulWidget {
  const SosIncidentStatusScreen({super.key, required this.incidentId});
  final String incidentId;

  @override
  State<SosIncidentStatusScreen> createState() =>
      _SosIncidentStatusScreenState();
}

class _SosIncidentStatusScreenState extends State<SosIncidentStatusScreen> {
  final _client = Supabase.instance.client;
  Map<String, dynamic>? _incident;
  List<Map<String, dynamic>> _acknowledgments = [];
  bool _loading = true;
  bool _refreshing = false;
  bool _resolved = false;
  bool _canResolve = false;
  bool _resolving = false;
  String? _error;
  Timer? _refreshTimer;
  RealtimeChannel? _incidentChannel;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
    _refreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (ModalRoute.of(context)?.isCurrent == true) unawaited(_refresh());
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    final channel = _incidentChannel;
    if (channel != null) unawaited(_client.removeChannel(channel));
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      final incident =
          await _client
              .from('ride_alerts')
              .select(
                'id,ride_id,profile_id,user_name,avatar_url,type,created_at,latitude,longitude,original_alert_id',
              )
              .eq('id', widget.incidentId)
              .inFilter('type', const ['sos', 'group_sos'])
              .maybeSingle();
      if (incident == null) throw StateError('Incident unavailable.');
      _watchIncident(incident['ride_id']?.toString());
      final originalId = incident['original_alert_id'] ?? incident['id'];
      final authId = _client.auth.currentUser?.id;
      final profile =
          authId == null
              ? null
              : await _client
                  .from('profiles')
                  .select('id')
                  .eq('auth_user_id', authId)
                  .maybeSingle();
      final events = await _client
          .from('ride_alerts')
          .select('id,type,created_at,original_alert_id,acknowledged_by')
          .eq('ride_id', incident['ride_id'])
          .eq('profile_id', incident['profile_id'])
          .gte('created_at', incident['created_at'])
          .inFilter('type', const [
            'safe',
            'sos',
            'sos_acknowledged',
            'group_acknowledged',
          ])
          .order('created_at');
      final responders = <String, Map<String, dynamic>>{};
      var resolved = false;
      var superseded = false;
      for (final event in events) {
        final type = event['type'];
        if (type == 'safe') resolved = true;
        if (type == 'sos' && event['id'] != incident['id']) superseded = true;
        final rider = (event['acknowledged_by'] ?? '').toString();
        if (event['original_alert_id'] == originalId &&
            rider.isNotEmpty &&
            (type == 'sos_acknowledged' || type == 'group_acknowledged')) {
          responders[rider] = event;
        }
      }
      if (!mounted) return;
      setState(() {
        _incident = incident;
        _resolved = resolved || superseded;
        _canResolve = profile?['id'] == incident['profile_id'] && !_resolved;
        _acknowledgments = responders.values.toList();
        _error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Incident status could not be refreshed.';
          _canResolve = false;
        });
      }
    } finally {
      _refreshing = false;
      if (mounted) setState(() => _loading = false);
    }
  }

  void _watchIncident(String? rideId) {
    if (!mounted ||
        rideId == null ||
        rideId.isEmpty ||
        _incidentChannel != null) {
      return;
    }
    _incidentChannel =
        _client
            .channel('incident-status:${identityHashCode(this)}')
            .onPostgresChanges(
              event: PostgresChangeEvent.insert,
              schema: 'public',
              table: 'ride_alerts',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'ride_id',
                value: rideId,
              ),
              callback: (_) {
                if (mounted && ModalRoute.of(context)?.isCurrent == true) {
                  unawaited(_refresh());
                }
              },
            )
            .subscribe();
  }

  Future<void> _callEmergency() async {
    try {
      if (await launchUrl(
        Uri(scheme: 'tel', path: '112'),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not open the emergency dialer.')),
    );
  }

  Future<void> _resolve() async {
    if (_resolving || _refreshing || !_canResolve) return;
    setState(() => _resolving = true);
    try {
      await _refresh();
      final incident = _incident;
      if (!mounted || !_canResolve || incident == null) return;
      await RealtimeCoordinator.instance.clearSOS(
        rideId: incident['ride_id'].toString(),
        profileId: incident['profile_id'].toString(),
        profileName: (incident['user_name'] ?? 'Rider').toString(),
        avatarUrl: (incident['avatar_url'] ?? '').toString(),
        latitude: (incident['latitude'] as num?)?.toDouble(),
        longitude: (incident['longitude'] as num?)?.toDouble(),
      );
      await _refresh();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Incident could not be marked resolved.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _resolving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final incident = _incident;
    return JourneyScreen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          JourneyHeader(
            title: 'SOS incident',
            leading: const JourneyBackButton(),
            trailing: IconButton(
              tooltip: 'Refresh incident',
              onPressed: _refresh,
              icon: const Icon(Icons.refresh),
            ),
          ),
          const SizedBox(height: 24),
          if (_loading)
            const RideLoadingIndicator(label: 'Checking incident…')
          else if (incident == null)
            AppErrorState(
              message: _error ?? 'Incident unavailable.',
              onRetry: _refresh,
            )
          else ...[
            PremiumCard(
              borderColor: AppColors.error,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _error != null
                        ? 'Status unconfirmed'
                        : _resolved
                        ? 'Incident closed'
                        : 'SOS active',
                    style: AppTypography.telemetry.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Emergency alert broadcast',
                    style: AppTypography.headlineSmall,
                  ),
                  Text('Rider: ${incident['user_name'] ?? 'Rider'}'),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text('Responder acknowledgments', style: AppTypography.titleMedium),
            if (_acknowledgments.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Awaiting a confirmed response.'),
              ),
            for (final event in _acknowledgments)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  event['type'] == 'sos_acknowledged'
                      ? 'Ride host'
                      : 'Group rider',
                ),
                subtitle: const Text('Alert acknowledged'),
                trailing: const Icon(
                  Icons.check_circle_outline,
                  color: AppColors.success,
                ),
              ),
          ],
          const SizedBox(height: 16),
          AppButton(
            label: 'Call emergency services',
            icon: Icons.call_rounded,
            variant: AppButtonVariant.danger,
            onPressed: _callEmergency,
          ),
          if (_canResolve) ...[
            const SizedBox(height: 8),
            AppButton(
              label: 'Mark incident resolved',
              variant: AppButtonVariant.outline,
              loading: _resolving,
              onPressed: _resolve,
            ),
          ],
        ],
      ),
    );
  }
}
