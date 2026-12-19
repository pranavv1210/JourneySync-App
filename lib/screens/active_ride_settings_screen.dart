import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_theme.dart';
import '../widgets/journey_screen.dart';

class ActiveRideSettingsScreen extends StatefulWidget {
  const ActiveRideSettingsScreen({
    super.key,
    required this.rideId,
    this.paused = false,
    this.backgroundTracking = false,
    this.onTogglePause,
    this.onFinish,
    this.onAutoPauseChanged,
  });

  final String rideId;
  final bool paused;
  final bool backgroundTracking;
  final VoidCallback? onTogglePause;
  final VoidCallback? onFinish;
  final ValueChanged<bool>? onAutoPauseChanged;

  @override
  State<ActiveRideSettingsScreen> createState() =>
      _ActiveRideSettingsScreenState();
}

class _ActiveRideSettingsScreenState extends State<ActiveRideSettingsScreen> {
  bool _autoPause = true;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _autoPause = prefs.getBool('rideAutoPause') ?? false;
    });
  }

  Future<void> _setAutoPause(bool value) async {
    setState(() => _autoPause = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('rideAutoPause', value);
    widget.onAutoPauseChanged?.call(value);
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
                    CheckboxListTile(
                      value: _autoPause,
                      onChanged: (value) => _setAutoPause(value ?? false),
                      title: const Text('Auto-pause when stopped'),
                      subtitle: const Text(
                        'Pauses timer at fuel or traffic stops',
                      ),
                    ),
                    const Divider(height: 1),
                    const CheckboxListTile(
                      value: false,
                      onChanged: null,
                      title: Text('Voice turn guidance'),
                      subtitle: Text('Unavailable in this build'),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      title: const Text('Background GPS tracking'),
                      subtitle: const Text(
                        'Keeps group location active when locked',
                      ),
                      trailing: Text(
                        widget.backgroundTracking
                            ? 'Permitted'
                            : 'Check access',
                        style: AppTypography.labelSmall,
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
                  onPressed:
                      widget.onTogglePause == null
                          ? null
                          : () {
                            Navigator.pop(context);
                            widget.onTogglePause!();
                          },
                  icon: const Icon(Icons.pause_rounded),
                  label: Text(
                    widget.paused ? 'Resume recording' : 'Pause recording',
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  onPressed:
                      widget.onFinish == null
                          ? null
                          : () {
                            Navigator.pop(context);
                            widget.onFinish!();
                          },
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
