import 'dart:async';
import 'package:flutter/material.dart';

import '../screens/explore_screen.dart';
import '../screens/home_screen.dart';
import '../screens/my_rides_screen.dart';
import '../screens/ride_now_screen.dart';
import '../screens/profile_screen.dart';
import '../services/app_navigation.dart';
import '../services/feedback_prompt_service.dart';
import 'journey_bottom_nav.dart';

enum AppMainTab { home, maps, groups, you }

class AuthenticatedAppShell extends StatefulWidget {
  const AuthenticatedAppShell({super.key});

  static final _shells = Expando<_AuthenticatedAppShellState>();

  static AppMainTab? selectedTabOf(BuildContext context) =>
      _shells[Navigator.of(context)]?._selected;

  static bool select(BuildContext context, AppMainTab tab) {
    final navigator = Navigator.of(context);
    final shell = _shells[navigator];
    final route = shell?._route;
    if (shell == null || route == null || !route.isActive) return false;
    shell._select(tab);
    if (!route.isCurrent) navigator.popUntil((entry) => entry == route);
    return true;
  }

  @override
  State<AuthenticatedAppShell> createState() => _AuthenticatedAppShellState();
}

class _AuthenticatedAppShellState extends State<AuthenticatedAppShell>
    with SingleTickerProviderStateMixin {
  AppMainTab _selected = AppMainTab.home;
  final Set<AppMainTab> _visited = {AppMainTab.home};
  NavigatorState? _navigator;
  ModalRoute<dynamic>? _route;
  late final _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    value: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _navigator = Navigator.of(context);
    _route = ModalRoute.of(context);
    AuthenticatedAppShell._shells[_navigator!] = this;
  }

  @override
  void dispose() {
    final navigator = _navigator;
    if (navigator != null && AuthenticatedAppShell._shells[navigator] == this) {
      AuthenticatedAppShell._shells[navigator] = null;
    }
    _fade.dispose();
    super.dispose();
  }

  void _select(AppMainTab tab) {
    if (tab == _selected) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _selected = tab;
      _visited.add(tab);
    });
    if (!MediaQuery.disableAnimationsOf(context)) _fade.forward(from: .65);
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _fade,
    child: IndexedStack(
      index: _selected.index,
      children: [
        for (final tab in AppMainTab.values)
          TickerMode(
            enabled: tab == _selected,
            child:
                !_visited.contains(tab)
                    ? const SizedBox.shrink()
                    : switch (tab) {
                      AppMainTab.home => const HomeScreen(),
                      AppMainTab.maps => const ExploreScreen(),
                      AppMainTab.groups => const MyRidesScreen(),
                      AppMainTab.you => const ProfileScreen(),
                    },
          ),
      ],
    ),
  );
}

class AppMainBottomNav extends StatelessWidget {
  const AppMainBottomNav({super.key, required this.currentTab});

  final AppMainTab currentTab;

  Future<void> _record(String feature) {
    return FeedbackPromptService.instance.recordFeatureUse(feature);
  }

  void _goHome(BuildContext context) {
    if (AuthenticatedAppShell.select(context, AppMainTab.home)) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _goMaps(BuildContext context) {
    if (AuthenticatedAppShell.select(context, AppMainTab.maps)) return;
    if (currentTab == AppMainTab.maps) return;
    _record('maps');
    Navigator.of(context).push(
      buildHorizontalAppRoute(
        const ExploreScreen(),
        forward: currentTab.index < AppMainTab.maps.index,
      ),
    );
  }

  void _goGroups(BuildContext context) {
    if (AuthenticatedAppShell.select(context, AppMainTab.groups)) return;
    if (currentTab == AppMainTab.groups) return;
    _record('groups');
    Navigator.of(context).push(
      buildHorizontalAppRoute(
        const MyRidesScreen(),
        forward: currentTab.index < AppMainTab.groups.index,
      ),
    );
  }

  void _goYou(BuildContext context) {
    if (AuthenticatedAppShell.select(context, AppMainTab.you)) return;
    if (currentTab == AppMainTab.you) return;
    Navigator.of(context).push(buildAppRoute(const ProfileScreen()));
  }

  void _recordRide(BuildContext context) {
    unawaited(_record('ride_launcher'));
    unawaited(pushAppRoute<void>(context, const RideNowScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return JourneyBottomNav(
      onCreate: () => _recordRide(context),
      destinations: [
        JourneyBottomNavDestination(
          icon: Icons.home_rounded,
          label: 'Home',
          active: currentTab == AppMainTab.home,
          onTap: () => _goHome(context),
        ),
        JourneyBottomNavDestination(
          icon: Icons.map_outlined,
          label: 'Maps',
          active: currentTab == AppMainTab.maps,
          onTap: () => _goMaps(context),
        ),
        JourneyBottomNavDestination(
          icon: Icons.groups_outlined,
          label: 'Groups',
          active: currentTab == AppMainTab.groups,
          onTap: () => _goGroups(context),
        ),
        JourneyBottomNavDestination(
          icon: Icons.person_outline_rounded,
          label: 'You',
          active: currentTab == AppMainTab.you,
          onTap: () => _goYou(context),
        ),
      ],
    );
  }
}
