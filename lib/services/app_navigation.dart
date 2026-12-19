import 'package:flutter/material.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

final RouteObserver<ModalRoute<void>> appRouteObserver =
    RouteObserver<ModalRoute<void>>();

Route<T> buildAppRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionDuration: const Duration(milliseconds: 360),
    reverseTransitionDuration: const Duration(milliseconds: 280),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final curve = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final fade = Tween<double>(begin: 0, end: 1).animate(curve);
      final slide = Tween<Offset>(
        begin: const Offset(0, 0.025),
        end: Offset.zero,
      ).animate(curve);
      final scale = Tween<double>(begin: 0.99, end: 1).animate(curve);
      return FadeTransition(
        opacity: fade,
        child: SlideTransition(
          position: slide,
          child: ScaleTransition(scale: scale, child: child),
        ),
      );
    },
  );
}

Route<T> buildHorizontalAppRoute<T>(Widget page, {bool forward = true}) {
  return PageRouteBuilder<T>(
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionDuration: const Duration(milliseconds: 340),
    reverseTransitionDuration: const Duration(milliseconds: 280),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final curve = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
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
