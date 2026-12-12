import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/ride_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_dialog.dart';
import '../widgets/app_toast.dart';
import '../widgets/journey_screen.dart';

class ActiveRideSettingsScreen extends StatefulWidget {
  const ActiveRideSettingsScreen({super.key, required this.rideId});

  final String rideId;

  @override
  State<ActiveRideSettingsScreen> createState() =>
      _ActiveRideSettingsScreenState();
}

class _ActiveRideSettingsScreenState extends State<ActiveRideSettingsScreen> {
  bool _autoPause = true;
  bool _voiceGuidance = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _autoPause = prefs.getBool('rideAutoPause') ?? true;
      _voiceGuidance = prefs.getBool('rideVoiceGuidance') ?? true;
    });
  }

  Future<void> _setAutoPause(bool value) async {
    setState(() => _autoPause = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('rideAutoPause', value);
  }

  Future<void> _setVoiceGuidance(bool value) async {
    setState(() => _voiceGuidance = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('rideVoiceGuidance', value);
  }

  Future<void> _pauseRecording() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await Supabase.instance.client
          .from('rides')
          .update({'status': 'paused'})
          .eq('id', widget.rideId);
      if (!mounted) return;
      showAppToast(
        context,
        'Recording paused. Reopen the ride to resume.',
        type: AppToastType.info,
      );
      Navigator.pop(context, 'paused');
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          'Could not pause recording.',
          type: AppToastType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _endRide() async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'End group ride?',
      message:
          'Live tracking will stop for the group and the ride summary will be created.',
      confirmLabel: 'End ride',
      cancelLabel: 'Keep riding',
      destructive: true,
    );
    if (confirmed != true || _busy) return;
    setState(() => _busy = true);
    try {
      await RideService().finishRide(widget.rideId);
      if (!mounted) return;
      Navigator.pop(context, 'ended');
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          'Could not end the ride.',
          type: AppToastType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const JourneyHeader(
                leading: JourneyBackButton(),
                title: 'Ride settings',
              ),
              const SizedBox(height: 24),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Column(
                  children: [
                    SwitchListTile.adaptive(
                      value: _autoPause,
                      onChanged: _busy ? null : _setAutoPause,
                      title: const Text('Auto-pause when stopped'),
                      subtitle: const Text(
                        'Pauses timer at fuel or traffic stops',
                      ),
                    ),
                    const Divider(height: 1),
                    SwitchListTile.adaptive(
                      value: _voiceGuidance,
                      onChanged: _busy ? null : _setVoiceGuidance,
                      title: const Text('Voice turn guidance'),
                      subtitle: const Text('Bluetooth helmet audio prompts'),
                    ),
                    const Divider(height: 1),
                    const ListTile(
                      title: Text('Background GPS tracking'),
                      subtitle: Text('Keeps group location active when locked'),
                      trailing: Text(
                        'Active',
                        style: TextStyle(color: AppColors.success),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _pauseRecording,
                  icon: const Icon(Icons.pause_rounded),
                  label: const Text('Pause recording'),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  onPressed: _busy ? null : _endRide,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.error,
                    foregroundColor: const Color(0xFF070707),
                  ),
                  icon: const Icon(Icons.stop_circle_outlined),
                  label: const Text('End & leave group ride'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
