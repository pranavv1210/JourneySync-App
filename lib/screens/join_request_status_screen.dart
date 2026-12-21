import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/app_navigation.dart';
import '../services/supabase_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/app_error_state.dart';
import '../widgets/journey_screen.dart';
import '../widgets/premium/glass_card.dart';
import '../widgets/ride_loading_indicator.dart';
import 'ride_lobby_screen.dart';

class JoinRequestStatusScreen extends StatefulWidget {
  const JoinRequestStatusScreen({
    super.key,
    required this.rideId,
    this.rideTitle,
    this.hostName,
  });

  final String rideId;
  final String? rideTitle;
  final String? hostName;

  @override
  State<JoinRequestStatusScreen> createState() =>
      _JoinRequestStatusScreenState();
}

class _JoinRequestStatusScreenState extends State<JoinRequestStatusScreen> {
  late Future<String?> _status = _load();
  bool _withdrawing = false;
  bool _checking = false;
  String? _lastStatus;
  Timer? _updates;
  RealtimeChannel? _membership;
  String? _viewerAuthId;
  String? _viewerProfileId;

  @override
  void initState() {
    super.initState();
    _updates = Timer.periodic(const Duration(seconds: 5), (_) {
      if (ModalRoute.of(context)?.isCurrent == true &&
          (_lastStatus == 'pending' || _lastStatus == 'requested')) {
        _refresh();
      }
    });
  }

  @override
  void dispose() {
    _updates?.cancel();
    final channel = _membership;
    if (channel != null) {
      unawaited(Supabase.instance.client.removeChannel(channel));
    }
    super.dispose();
  }

  Future<String> _profileId() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) throw StateError('Authentication required.');
    final cached = _viewerProfileId;
    if (_viewerAuthId == user.id && cached != null) return cached;
    final row =
        await client
            .from('profiles')
            .select('id')
            .eq('auth_user_id', user.id)
            .maybeSingle();
    final id = (row?['id'] ?? '').toString();
    if (id.isEmpty) throw StateError('Profile unavailable.');
    _viewerAuthId = user.id;
    _viewerProfileId = id;
    if (mounted && _membership == null) {
      _membership =
          client
              .channel('join-request:${identityHashCode(this)}')
              .onPostgresChanges(
                event: PostgresChangeEvent.all,
                schema: 'public',
                table: 'ride_members',
                filter: PostgresChangeFilter(
                  type: PostgresChangeFilterType.eq,
                  column: 'ride_id',
                  value: widget.rideId,
                ),
                callback: (_) {
                  if (mounted && ModalRoute.of(context)?.isCurrent == true) {
                    _refresh();
                  }
                },
              )
              .subscribe();
    }
    return id;
  }

  Future<String?> _load() async {
    _checking = true;
    try {
      final id = await _profileId();
      final status = await SupabaseService().fetchRideMembershipStatus(
        rideId: widget.rideId,
        userId: id,
      );
      _lastStatus = status?.toLowerCase();
      return status;
    } finally {
      _checking = false;
    }
  }

  void _refresh() {
    if (_checking || _withdrawing) return;
    setState(() => _status = _load());
  }

  Future<void> _withdraw() async {
    if (_withdrawing) return;
    setState(() => _withdrawing = true);
    try {
      final id = await _profileId();
      final rows = await Supabase.instance.client
          .from('ride_members')
          .delete()
          .eq('ride_id', widget.rideId)
          .eq('member_id', id)
          .inFilter('status', ['pending', 'requested'])
          .select('ride_id');
      if (!mounted) return;
      if (rows.isNotEmpty) {
        Navigator.pop(context, true);
      } else {
        setState(() => _status = _load());
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Request could not be withdrawn.')),
        );
      }
    } finally {
      if (mounted) setState(() => _withdrawing = false);
    }
  }

  @override
  Widget build(BuildContext context) => JourneyScreen(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        JourneyHeader(
          leading: const JourneyBackButton(),
          title: 'Join request',
          trailing: IconButton(
            tooltip: 'Refresh status',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ),
        const SizedBox(height: 24),
        FutureBuilder<String?>(
          future: _status,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const RideLoadingIndicator(label: 'Checking request…');
            }
            if (snapshot.hasError) {
              return AppErrorState(
                message: 'The join request could not be checked.',
                onRetry: _refresh,
              );
            }
            final status = snapshot.data?.toLowerCase();
            final pending = status == 'pending' || status == 'requested';
            final approved =
                status == '' ||
                status == 'joined' ||
                status == 'approved' ||
                status == 'accepted';
            final declined = status == 'declined' || status == 'rejected';
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PremiumCard(
                  child: Column(
                    children: [
                      Icon(
                        pending
                            ? Icons.hourglass_top_rounded
                            : approved
                            ? Icons.check_circle_outline_rounded
                            : Icons.info_outline,
                        size: 36,
                        color: approved ? AppColors.success : AppColors.primary,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        pending
                            ? 'Pending host approval'
                            : approved
                            ? 'Joined'
                            : declined
                            ? 'Request declined'
                            : 'No active join request',
                        style: AppTypography.headlineSmall,
                        textAlign: TextAlign.center,
                      ),
                      if (widget.rideTitle != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          widget.rideTitle!,
                          textAlign: TextAlign.center,
                          style: AppTypography.titleMedium,
                        ),
                      ],
                      if (pending) ...[
                        const SizedBox(height: 8),
                        Text(
                          widget.hostName == null
                              ? 'Waiting for the ride host to review your request.'
                              : 'Waiting for ${widget.hostName} to review your request.',
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ],
                  ),
                ),
                if (pending || approved) ...[
                  const SizedBox(height: 16),
                  AppButton(
                    label: pending ? 'Withdraw request' : 'Open ride lobby',
                    variant:
                        pending
                            ? AppButtonVariant.outline
                            : AppButtonVariant.primary,
                    loading: _withdrawing,
                    onPressed:
                        pending
                            ? _withdraw
                            : () => replaceWithAppRoute(
                              context,
                              RideLobbyScreen(rideId: widget.rideId),
                            ),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    ),
  );
}
