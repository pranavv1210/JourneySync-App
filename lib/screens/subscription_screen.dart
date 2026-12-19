import 'package:flutter/material.dart';

import '../models/subscription_status.dart';
import '../services/subscription_service.dart';
import '../theme/app_theme.dart';
import '../widgets/journey_screen.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({
    super.key,
    this.gateway = const SubscriptionService(),
  });

  final SubscriptionGateway gateway;

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  late Future<SubscriptionStatus> _status;

  @override
  void initState() {
    super.initState();
    _status = widget.gateway.fetchStatus();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: JourneyHeader(
                leading: JourneyBackButton(),
                title: 'JourneySync plans',
              ),
            ),
            Expanded(
              child: FutureBuilder<SubscriptionStatus>(
                future: _status,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    );
                  }
                  if (snapshot.hasError) {
                    return _StatusError(
                      onRetry:
                          () => setState(() {
                            _status = widget.gateway.fetchStatus();
                          }),
                    );
                  }
                  return _PlanContent(
                    status:
                        snapshot.data ??
                        const SubscriptionStatus.billingUnavailable(),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanContent extends StatelessWidget {
  const _PlanContent({required this.status});

  final SubscriptionStatus status;

  static const _freeFeatures = <String>[
    'Core GPS activity recording & history',
    'Group ride creation, joining & live coordination',
    'Emergency SOS & rider safety alerts',
    'Activity sharing, profile & garage',
  ];

  static const _proFeatures = <String>[
    'Advanced activity & elevation analytics',
    'Deeper route & segment analysis',
    'Expanded personal riding insights',
  ];

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
      children: [
        _PlanPanel(
          title: 'JourneySync Free',
          description: 'Included for every rider',
          features: _freeFeatures,
          active: !status.isPro,
        ),
        const SizedBox(height: 14),
        _PlanPanel(
          title: 'JourneySync Pro',
          description: 'Planned future capabilities',
          features: _proFeatures,
          accent: true,
          active: status.isPro,
        ),
      ],
    );
  }
}

class _PlanPanel extends StatelessWidget {
  const _PlanPanel({
    required this.title,
    required this.description,
    required this.features,
    this.active = false,
    this.accent = false,
  });

  final String title;
  final String description;
  final List<String> features;
  final bool active;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final border = accent ? AppColors.primary : AppColors.divider;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color:
            accent
                ? AppColors.primary.withValues(alpha: 0.06)
                : AppColors.surface,
        border: Border.all(color: border, width: accent ? 1.4 : 1),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: AppTypography.headlineMedium.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              if (active)
                const _Pill(label: 'Current plan')
              else if (accent)
                const _Pill(label: 'Coming soon', accent: true),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            description,
            style: AppTypography.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          for (final feature in features)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.check_circle_rounded,
                    size: 18,
                    color: accent ? AppColors.primary : AppColors.forest,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      feature,
                      style: AppTypography.bodyMedium.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, this.accent = false});

  final String label;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color:
            accent
                ? AppColors.primary.withValues(alpha: 0.14)
                : AppColors.forest.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        style: AppTypography.labelSmall.copyWith(
          color: accent ? AppColors.primaryLight : AppColors.forestLight,
        ),
      ),
    );
  }
}

class _StatusError extends StatelessWidget {
  const _StatusError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              color: AppColors.textTertiary,
              size: 40,
            ),
            const SizedBox(height: 12),
            Text(
              'Plan status is unavailable',
              style: AppTypography.headlineSmall.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}
