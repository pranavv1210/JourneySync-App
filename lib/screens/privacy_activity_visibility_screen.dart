import 'package:flutter/material.dart';

import '../services/social_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/app_error_state.dart';
import '../widgets/app_toast.dart';
import '../widgets/journey_screen.dart';
import '../widgets/ride_loading_indicator.dart';

class PrivacyActivityVisibilityScreen extends StatefulWidget {
  const PrivacyActivityVisibilityScreen({super.key});

  @override
  State<PrivacyActivityVisibilityScreen> createState() =>
      _PrivacyActivityVisibilityScreenState();
}

class _PrivacyActivityVisibilityScreenState
    extends State<PrivacyActivityVisibilityScreen> {
  final SocialService _service = SocialService();
  bool _loading = true;
  bool _saving = false;
  bool _publicActivities = false;
  bool _showRoute = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final settings = await _service.fetchMyPrivacySettings();
      if (!mounted) return;
      setState(() {
        _publicActivities = settings?['activity_visibility'] == 'public';
        _showRoute = settings?['show_route'] == true;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Privacy settings could not be loaded.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await _service.saveMyPrivacySettings(
        publicActivities: _publicActivities,
        showRoute: _showRoute,
      );
      if (!mounted) return;
      showAppToast(
        context,
        'Privacy settings saved.',
        type: AppToastType.success,
      );
    } catch (_) {
      if (!mounted) return;
      showAppToast(
        context,
        'Privacy settings could not be saved.',
        type: AppToastType.error,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return JourneyScreen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const JourneyHeader(
            title: 'Privacy',
            subtitle: 'Choose what other riders can see',
          ),
          const SizedBox(height: 24),
          if (_loading)
            const RideLoadingIndicator(label: 'Loading privacy settings...')
          else if (_error.isNotEmpty)
            AppErrorState(message: _error, onRetry: _load)
          else ...[
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Share completed activities'),
              subtitle: const Text(
                'When off, your completed rides do not appear in the activity feed.',
              ),
              value: _publicActivities,
              onChanged:
                  (value) => setState(() {
                    _publicActivities = value;
                    if (!value) _showRoute = false;
                  }),
            ),
            const Divider(),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Include route geometry'),
              subtitle: const Text(
                'Your route stays hidden unless both sharing options are enabled.',
              ),
              value: _showRoute,
              onChanged:
                  _publicActivities
                      ? (value) => setState(() => _showRoute = value)
                      : null,
            ),
            const SizedBox(height: 24),
            AppButton(
              label: _saving ? 'Saving...' : 'Save privacy settings',
              onPressed: _saving ? null : _save,
            ),
            const SizedBox(height: 16),
            Text(
              'New accounts and existing accounts without a saved preference are private by default.',
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
