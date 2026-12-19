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
    if (_saving) return;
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
            leading: JourneyBackButton(),
            title: 'Privacy & visibility',
          ),
          const SizedBox(height: 24),
          if (_loading)
            const RideLoadingIndicator(label: 'Loading privacy settings...')
          else if (_error.isNotEmpty)
            AppErrorState(message: _error, onRetry: _load)
          else ...[
            Text(
              'Default activity visibility',
              style: AppTypography.titleMedium,
            ),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  _visibilityOption(
                    'Everyone',
                    'Visible in public discovery and feed',
                    true,
                  ),
                  const Divider(height: 1),
                  const ListTile(
                    enabled: false,
                    leading: Icon(Icons.groups_outlined),
                    title: Text('Followers only'),
                    subtitle: Text('Unavailable'),
                  ),
                  const Divider(height: 1),
                  _visibilityOption(
                    'Only you',
                    'Private personal riding log',
                    false,
                  ),
                ],
              ),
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
                  _publicActivities && !_saving
                      ? (value) => setState(() => _showRoute = value)
                      : null,
            ),
            const ListTile(
              enabled: false,
              leading: Icon(Icons.location_off_outlined),
              title: Text('Hide home start/end radius'),
              subtitle: Text(
                'Location masking is unavailable. Keep route sharing off to hide your route.',
              ),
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

  Widget _visibilityOption(String title, String subtitle, bool public) {
    final selected = _publicActivities == public;
    return Semantics(
      selected: selected,
      child: ListTile(
        leading: Icon(
          selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
          color: selected ? AppColors.primary : AppColors.textSecondary,
        ),
        title: Text(title),
        subtitle: Text(subtitle),
        onTap:
            _saving
                ? null
                : () => setState(() {
                  _publicActivities = public;
                  if (!public) _showRoute = false;
                }),
      ),
    );
  }
}
