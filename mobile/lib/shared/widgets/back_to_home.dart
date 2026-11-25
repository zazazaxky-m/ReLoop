import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Android back on a page that has nothing to pop (a bottom-nav tab or a page
/// opened with `context.go`) returns to [home] instead of closing the app.
/// On [home] itself, or when there is a page to pop, back behaves as usual.
///
/// Two parts: the [PopScope] tells Android (predictive back, Android 16+)
/// that the app handles back on this page, otherwise the system closes the
/// app without asking Flutter; the [BackButtonListener] does the navigation.
class BackToHome extends StatelessWidget {
  const BackToHome({super.key, required this.home, required this.child});

  final String home;
  final Widget child;

  bool _leaveToDefault(GoRouter router) =>
      router.state.matchedLocation == home || router.canPop();

  @override
  Widget build(BuildContext context) {
    final router = GoRouter.of(context);
    return PopScope(
      canPop: _leaveToDefault(router),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) router.go(home);
      },
      child: BackButtonListener(
        onBackButtonPressed: () async {
          if (_leaveToDefault(router)) return false;
          router.go(home);
          return true;
        },
        child: child,
      ),
    );
  }
}
