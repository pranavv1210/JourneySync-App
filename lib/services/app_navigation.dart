import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

final RouteObserver<ModalRoute<void>> appRouteObserver =
    RouteObserver<ModalRoute<void>>();

Route<T> buildAppRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionDuration: AppDurations.pageTransition,
    reverseTransitionDuration: AppDurations.pageExit,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final curve = CurvedAnimation(
        parent: animation,
        curve: AppCurves.surfaceEnter,
        reverseCurve: AppCurves.surfaceExit.flipped,
      );
      final fade = Tween<double>(begin: 0, end: 1).animate(curve);
      final slide = Tween<Offset>(
        begin: const Offset(0, 0.025),
        end: Offset.zero,
      ).animate(curve);
      return FadeTransition(
        opacity: fade,
        child: SlideTransition(position: slide, child: child),
      );
    },
  );
}

Route<T> buildHorizontalAppRoute<T>(Widget page, {bool forward = true}) {
  return PageRouteBuilder<T>(
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionDuration: AppDurations.pageTransition,
    reverseTransitionDuration: AppDurations.pageExit,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final curve = CurvedAnimation(
        parent: animation,
        curve: AppCurves.surfaceEnter,
        reverseCurve: AppCurves.surfaceExit.flipped,
      );
      final slide = Tween<Offset>(
        begin: Offset(forward ? 0.08 : -0.08, 0),
        end: Offset.zero,
      ).animate(curve);
      return FadeTransition(
        opacity: Tween<double>(begin: 0.72, end: 1).animate(curve),
        child: SlideTransition(position: slide, child: child),
      );
    },
  );
}

Future<T?> pushAppRoute<T>(BuildContext context, Widget page) {
  return Navigator.of(context).push<T>(buildAppRoute<T>(page));
}

Future<T?> replaceWithAppRoute<T, TO>(BuildContext context, Widget page) {
  return Navigator.of(context).pushReplacement<T, TO>(buildAppRoute<T>(page));
}

Future<T?> replaceAllWithAppRoute<T>(BuildContext context, Widget page) {
  return Navigator.of(
    context,
  ).pushAndRemoveUntil<T>(buildAppRoute<T>(page), (_) => false);
}
