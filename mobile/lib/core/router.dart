import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../core/auth_provider.dart';
import '../core/models.dart';
import '../core/page_transitions.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/register_screen.dart';
import '../features/dashboard/user_dashboard_screen.dart';
import '../features/dashboard/pengepul_dashboard_screen.dart';
import '../features/scan/scan_screen.dart';
import '../features/wallet/wallet_screen.dart';
import '../features/wallet/redemption_screen.dart';
import '../features/wallet/payout_account_form.dart';
import '../features/map/map_screen.dart';
import '../features/campaigns/campaigns_screen.dart';
import '../features/pickup/pickup_screen.dart';
// Admin travel/compliance screens are not yet linked from the admin shell;
// imports removed together with their GoRoute entries below to keep the
// release build green. Restore the routes once the screens land.
import '../features/profile/profile_screen.dart';
import '../features/trash_bag/trash_bag_screen.dart';
import '../features/machine/machine_detail_screen.dart';
import '../features/pengepul/area_map_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/legal/terms_screen.dart';
import '../features/legal/privacy_screen.dart';
import '../features/about/about_screen.dart';
import '../features/auth/forgot_password_screen.dart';
import '../features/admin/admin_dashboard_screen.dart';
import '../features/admin/admin_machines_screen.dart';
import '../features/admin/admin_machine_detail_screen.dart';
import '../features/admin/admin_pickups_screen.dart';
import '../features/admin/admin_campaigns_screen.dart';
import '../features/admin/admin_waste_types_screen.dart';
import '../features/admin/admin_partners_screen.dart';
import '../features/admin/admin_trips_screen.dart';
import '../features/admin/admin_reports_screen.dart';
import '../features/admin/admin_shell.dart';
import '../shared/widgets/back_to_home.dart';
import '../features/admin/admin_compliance_screen.dart';
import '../features/admin/account_security_screen.dart';
import '../features/admin/admin_travel_agents_screen.dart';
import '../features/pickup/tourism_pickups_screen.dart';
import '../features/superadmin/superadmin_resource_screen.dart';
import '../features/superadmin/superadmin_dashboard_screen.dart';
import '../features/superadmin/superadmin_reconciliation_screen.dart';
import '../features/superadmin/superadmin_organizations_screen.dart';
import '../features/superadmin/superadmin_users_screen.dart';
import '../features/superadmin/superadmin_regions_screen.dart';
import '../features/superadmin/superadmin_system_screen.dart';
import '../shared/widgets/adaptive_layout.dart';
import '../shared/widgets/reloop_logo.dart';
import '../shared/widgets/side_navigation.dart';
import '../services/notification_service.dart';
import '../services/analytics_service.dart';
import '../services/secure_read.dart';
import '../theme/colors.dart';
import '../theme/dimens.dart';
import '../theme/icons.dart';

class AppRouter {
  final AuthProvider authProvider;
  final NotificationService _notifService;
  final AnalyticsService _analytics;

  AppRouter(this.authProvider, this._notifService, {AnalyticsService? analytics})
      : _analytics = analytics ?? AnalyticsService() {
    _notifService.onNotificationTap = _handleNotificationTap;
  }

  void _handleNotificationTap(String route, Map<String, String>? params) {
    final currentRoute = router.routerDelegate.currentConfiguration.uri.path;
    if (currentRoute == route) return;
    if (params != null && params.isNotEmpty) {
      final uri = Uri(path: route, queryParameters: params);
      router.go(uri.toString());
    } else {
      router.go(route);
    }
  }

  void _trackScreenView(String? location) {
    if (location == null) return;
    final name = _screenNameMap[location] ?? location;
    _analytics.logScreenView(screenName: name);
  }

  // Mirrors AuthProvider.dashboardRoute: each prefix's allowed roles map
  // 1:1 to the role that owns that home route, so redirecting a
  // wrong-role user to their own dashboardRoute can never re-trigger this
  // same guard (no redirect loop). The backend independently enforces the
  // same RBAC on every API call — this only stops the UI from rendering a
  // screen the user has no access to in the first place.
  static const Map<String, List<AppRole>> _roleGuardedPrefixes = {
    '/superadmin': [AppRole.SUPERADMIN],
    '/admin': [AppRole.ADMIN, AppRole.SUPERADMIN],
    '/pengepul': [AppRole.PENGEPUL],
    '/dashboard': [AppRole.USER],
    // Deposits are USER-only on the backend (/api/scan, /api/sessions).
    '/scan': [AppRole.USER],
  };

  static const _screenNameMap = {
    '/login': 'Login',
    '/register': 'Register',
    '/dashboard': 'Dashboard',
    '/pengepul/dashboard': 'Dashboard Pengepul',
    '/scan': 'Scan',
    '/wallet': 'Wallet',
    '/wallet/redemption': 'Redemption',
    '/map': 'Map',
    '/campaigns': 'Campaigns',
    '/pickup': 'Pickup',
    '/profile': 'Profile',
    '/trash-bags': 'Trash Bag',
    '/notifications': 'Notifications',
  };

  late final router = GoRouter(
    refreshListenable: authProvider,
    initialLocation: '/splash',
    routes: [
      GoRoute(
        path: '/splash',
        pageBuilder: (context, state) => buildPage(
          key: state.pageKey,
          child: const _SplashScreen(),
          style: styleForPath(state.matchedLocation),
        ),
      ),
      GoRoute(
        path: '/forgot-password',
        pageBuilder: (context, state) => buildPage(
          key: state.pageKey,
          child: const ForgotPasswordScreen(),
          style: styleForPath(state.matchedLocation),
        ),
      ),
      GoRoute(
        path: '/about',
        pageBuilder: (context, state) => buildPage(
          key: state.pageKey,
          child: const AboutScreen(),
          style: styleForPath(state.matchedLocation),
        ),
      ),
      GoRoute(
        path: '/terms',
        pageBuilder: (context, state) => buildPage(
          key: state.pageKey,
          child: const TermsScreen(),
          style: styleForPath(state.matchedLocation),
        ),
      ),
      GoRoute(
        path: '/privacy',
        pageBuilder: (context, state) => buildPage(
          key: state.pageKey,
          child: const PrivacyScreen(),
          style: styleForPath(state.matchedLocation),
        ),
      ),
      GoRoute(
        path: '/onboarding',
        pageBuilder: (context, state) => buildPage(
          key: state.pageKey,
          child: const OnboardingScreen(),
          style: styleForPath(state.matchedLocation),
        ),
      ),
      GoRoute(
        path: '/login',
        pageBuilder: (context, state) => buildPage(
          key: state.pageKey,
          child: const LoginScreen(),
          style: styleForPath(state.matchedLocation),
        ),
      ),
      GoRoute(
        path: '/register',
        pageBuilder: (context, state) => buildPage(
          key: state.pageKey,
          child: const RegisterScreen(),
          style: styleForPath(state.matchedLocation),
        ),
      ),
      ShellRoute(
        builder: (context, state, child) => _AppScaffold(child: child),
        routes: [
          GoRoute(
            path: '/dashboard',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const UserDashboardScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/pengepul/dashboard',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const PengepulDashboardScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/scan',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const ScanScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/wallet',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const WalletScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/map',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const MapScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/campaigns',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const CampaignsScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/pickup',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const PickupScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/profile',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const ProfileScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/pengepul/area',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const AreaMapScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/pengepul/tourism-pickups',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const TourismPickupsScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          // Admin routes
          GoRoute(
            path: '/admin',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const AdminDashboardScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/admin/machines',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const AdminMachinesScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/admin/machines/:id/detail',
            pageBuilder: (context, state) {
              final id = state.pathParameters['id']!;
              return _shellPage(
                key: state.pageKey,
                child: AdminMachineDetailScreen(machineId: id),
                style: styleForPath(state.matchedLocation),
              );
            },
          ),
          GoRoute(
            path: '/admin/pickups',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const AdminPickupsScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/admin/travel-agents',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const AdminTravelAgentsScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/admin/compliance',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const AdminComplianceScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/admin/account-security',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const AccountSecurityScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/admin/campaigns',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const AdminCampaignsScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/admin/waste-types',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const AdminWasteTypesScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/admin/partners',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const AdminPartnersScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/admin/trips',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const AdminTripsScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/admin/reports',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const AdminReportsScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/superadmin',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const SuperadminDashboardScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/superadmin/organizations',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const SuperadminOrganizationsScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/superadmin/machines',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const AdminMachinesScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/superadmin/machines/:id/detail',
            pageBuilder: (context, state) {
              final id = state.pathParameters['id']!;
              return _shellPage(
                key: state.pageKey,
                child: AdminMachineDetailScreen(machineId: id),
                style: styleForPath(state.matchedLocation),
              );
            },
          ),
          GoRoute(
            path: '/superadmin/users',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const SuperadminUsersScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/superadmin/partnerships',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const SuperadminResourceScreen(
                title: 'Kemitraan',
                endpoint: '/api/partnerships',
                rootKey: 'partnerships',
                primaryFields: ['organization'],
                secondaryFields: ['collectorUser', 'contactName'],
                action: SuperadminResourceAction.partnership,
              ),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/superadmin/redemptions',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const SuperadminResourceScreen(
                title: 'Pencairan',
                endpoint: '/api/redemptions?queue=1',
                rootKey: 'redemptions',
                primaryFields: ['amount'],
                secondaryFields: ['provider', 'user'],
                action: SuperadminResourceAction.redemption,
              ),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/superadmin/reconciliation',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const SuperadminReconciliationScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/superadmin/regions',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const SuperadminRegionsScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/superadmin/waste-types',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const AdminWasteTypesScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/superadmin/security',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const SuperadminSystemScreen(
                title: 'Log Keamanan',
                mode: SuperadminSystemMode.security,
              ),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/superadmin/config',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const SuperadminSystemScreen(
                title: 'Konfigurasi Global',
                mode: SuperadminSystemMode.config,
              ),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/superadmin/audit',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const SuperadminSystemScreen(
                title: 'Audit Log',
                mode: SuperadminSystemMode.audit,
              ),
              style: styleForPath(state.matchedLocation),
            ),
          ),
          GoRoute(
            path: '/superadmin/reports',
            pageBuilder: (context, state) => _shellPage(
              key: state.pageKey,
              child: const AdminReportsScreen(),
              style: styleForPath(state.matchedLocation),
            ),
          ),
        ],
      ),

      GoRoute(
        path: '/wallet/redemption',
        pageBuilder: (context, state) => buildPage(
          key: state.pageKey,
          child: const RedemptionScreen(),
          style: styleForPath(state.matchedLocation),
        ),
      ),
      GoRoute(
        path: '/wallet/redemption/create',
        pageBuilder: (context, state) => buildPage(
          key: state.pageKey,
          child: const PayoutAccountForm(),
          style: styleForPath(state.matchedLocation),
        ),
      ),
      GoRoute(
        path: '/wallet/add-account',
        pageBuilder: (context, state) => buildPage(
          key: state.pageKey,
          child: const PayoutAccountForm(),
          style: styleForPath(state.matchedLocation),
        ),
      ),
      GoRoute(
        path: '/trash-bags',
        pageBuilder: (context, state) => buildPage(
          key: state.pageKey,
          child: const TrashBagScreen(),
          style: styleForPath(state.matchedLocation),
        ),
      ),
      GoRoute(
        path: '/notifications',
        pageBuilder: (context, state) => buildPage(
          key: state.pageKey,
          child: const NotificationsScreen(),
          style: styleForPath(state.matchedLocation),
        ),
      ),
      GoRoute(
        path: '/machine/:code/detail',
        pageBuilder: (context, state) {
          final code = state.pathParameters['code']!;
          return buildPage(
            key: state.pageKey,
            child: MachineDetailScreen(machineCode: code),
            style: styleForPath(state.matchedLocation),
          );
        },
      ),
    ],
    redirect: (context, state) {
      final location = state.matchedLocation;
      _trackScreenView(location);
      final isAuthenticated = authProvider.isAuthenticated;
      final isAuthRoute = location == '/login' ||
          location == '/register' ||
          location == '/onboarding' ||
          location == '/forgot-password';
      final isSplash = location == '/splash';

      if (isSplash) return null;
      if (!isAuthenticated && !isAuthRoute) {
        return '/login?redirect=${Uri.encodeComponent(location)}';
      }
      if (isAuthenticated && isAuthRoute) {
        final redirect = state.uri.queryParameters['redirect'];
        if (redirect != null) return redirect;
        return authProvider.dashboardRoute;
      }
      if (isAuthenticated) {
        final role = authProvider.user?.role;
        for (final entry in _roleGuardedPrefixes.entries) {
          final allowed = role != null && entry.value.contains(role);
          if (location.startsWith(entry.key) && !allowed) {
            return authProvider.dashboardRoute;
          }
        }
      }
      return null;
    },
  );
}

/// Shown while the session is checked. The system's own splash screen looks the
/// same (`launch_background.xml`, `values-v31/styles.xml` and
/// `LaunchScreen.storyboard`), so it simply stays until there is something new
/// to show: the first real screen, or a spinner when the check is slow.
class _SplashScreen extends StatefulWidget {
  const _SplashScreen();

  @override
  State<_SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<_SplashScreen> {
  static const _logoHeight = 96.0;

  Timer? _slow;
  bool _systemSplash = true;

  @override
  void initState() {
    super.initState();
    RendererBinding.instance.deferFirstFrame();
    _slow = Timer(const Duration(seconds: 1), () => setState(_leaveSystemSplash));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAuth();
    });
  }

  @override
  void dispose() {
    _slow?.cancel();
    _leaveSystemSplash();
    super.dispose();
  }

  void _leaveSystemSplash() {
    if (!_systemSplash) return;
    _systemSplash = false;
    RendererBinding.instance.allowFirstFrame();
  }

  Future<void> _checkAuth() async {
    final auth = context.read<AuthProvider>();
    await auth.checkSession();

    final storage = const FlutterSecureStorage();
    final onboardingDone = await storage.readOrDrop('onboarding_completed');

    if (!mounted) return;
    _slow?.cancel();
    if (onboardingDone != 'true') {
      context.go('/onboarding');
    } else if (auth.isAuthenticated) {
      context.go(auth.dashboardRoute);
    } else {
      context.go('/login');
    }
    _leaveSystemSplash();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.reloopBackground,
      body: Center(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            const ReLoopLogo(compact: true, height: _logoHeight),
            // Outside the logo's box, so the logo stays in the middle.
            if (!_systemSplash)
              const Positioned(
                left: 0,
                right: 0,
                top: _logoHeight + ReLoopSpacing.xxxl,
                child: Center(
                  child: SizedBox.square(
                    dimension: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: ReLoopColors.brand500,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AppScaffold extends StatelessWidget {
  const _AppScaffold({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // The keyboard of a dialog is not for the page behind it, which would
    // squeeze itself into the little room that is left.
    final media = MediaQuery.of(context);
    final covered = !(ModalRoute.isCurrentOf(context) ?? true);
    return MediaQuery(
      data: covered ? media.removeViewInsets(removeBottom: true) : media,
      child: Builder(builder: _buildShell),
    );
  }

  Widget _buildShell(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final location = GoRouterState.of(context).matchedLocation;
    final user = auth.user;
    final isCollector = user?.role == AppRole.PENGEPUL;
    final isAdmin = user?.role == AppRole.ADMIN || user?.role == AppRole.SUPERADMIN;

    if (isAdmin) {
      if (location == '/profile') return AdminShell(title: 'Profil', child: child);
      return child;
    }

    final items = isCollector ? _pengepulNavItems : _userNavItems;
    var currentIndex = items.indexWhere((item) => location.startsWith(item['path'] as String));
    if (currentIndex < 0) currentIndex = 0;

    void open(int index) => context.go(items[index]['path'] as String);

    return LayoutBuilder(
      builder: (context, constraints) {
        final side = hasSideNavigation(constraints.biggest);
        return Scaffold(
          body: Row(
            children: [
              if (side) ...[
                SideNavigation(
                  items: [
                    for (final (index, item) in items.indexed)
                      SideNavigationItem(
                        icon: item['icon'] as IconData,
                        label: item['label'] as String,
                        selected: index == currentIndex,
                        primary: item['path'] == '/scan',
                        onTap: () => open(index),
                      ),
                  ],
                ),
                VerticalDivider(width: 1, color: context.reloopBorder),
              ],
              Expanded(child: SafeArea(left: !side, bottom: false, child: child)),
            ],
          ),
          bottomNavigationBar: side
              ? null
              : _CustomBottomNavBar(selectedIndex: currentIndex, items: items, onTap: open),
        );
      },
    );
  }
}

class _CustomBottomNavBar extends StatelessWidget {
  const _CustomBottomNavBar({required this.selectedIndex, required this.items, required this.onTap});
  final int selectedIndex;
  final List<Map<String, dynamic>> items;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset + 4),
      child: Container(
        height: 60,
        decoration: BoxDecoration(
          color: context.reloopSurfaceRaised.withValues(alpha: .98),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: context.reloopBorder),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: context.isDarkMode ? .38 : .08),
              blurRadius: context.isDarkMode ? 22 : 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: List.generate(items.length, (index) {
            final item = items[index];
            final selected = selectedIndex == index;
            final primary = item['path'] == '/scan';
            final color = selected ? context.reloopBrandText : context.reloopMuted;
            final icon = (selected ? item['selectedIcon'] : item['icon']) as IconData;
            return Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => onTap(index),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: primary ? 44 : (selected ? 42 : 36),
                      height: primary ? 39 : 34,
                      decoration: BoxDecoration(
                        color: primary ? ReLoopColors.brand600 : selected ? context.reloopBrandSoft : Colors.transparent,
                        borderRadius: BorderRadius.circular(primary ? 13 : 11),
                        boxShadow: primary ? const [BoxShadow(color: Color(0x28249A4D), blurRadius: 12, offset: Offset(0, 4))] : null,
                      ),
                      child: Icon(icon, size: primary ? 24 : 22, color: primary ? Colors.white : color),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item['label'] as String,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      // The bar has a fixed height, so its labels grow only a little.
                      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                      style: TextStyle(fontSize: 11, height: 1.2, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: color),
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

const _userNavItems = [
  {'path': '/dashboard', 'icon': ReLoopIcons.dashboard, 'selectedIcon': ReLoopIcons.dashboard, 'label': 'Beranda'},
  {'path': '/map', 'icon': ReLoopIcons.map, 'selectedIcon': ReLoopIcons.map, 'label': 'Peta'},
  {'path': '/scan', 'icon': ReLoopIcons.scan, 'selectedIcon': ReLoopIcons.scan, 'label': 'Scan'},
  {'path': '/wallet', 'icon': ReLoopIcons.wallet, 'selectedIcon': ReLoopIcons.wallet, 'label': 'Dompet'},
  {'path': '/profile', 'icon': ReLoopIcons.user, 'selectedIcon': ReLoopIcons.user, 'label': 'Profil'},
];

const _pengepulNavItems = [
  {'path': '/pengepul/dashboard', 'icon': ReLoopIcons.dashboard, 'selectedIcon': ReLoopIcons.dashboard, 'label': 'Beranda'},
  {'path': '/pickup', 'icon': ReLoopIcons.pickup, 'selectedIcon': ReLoopIcons.pickup, 'label': 'Tugas'},
  {'path': '/map', 'icon': ReLoopIcons.map, 'selectedIcon': ReLoopIcons.map, 'label': 'Peta'},
  {'path': '/pengepul/area', 'icon': ReLoopIcons.location, 'selectedIcon': ReLoopIcons.location, 'label': 'Area'},
  {'path': '/profile', 'icon': ReLoopIcons.user, 'selectedIcon': ReLoopIcons.user, 'label': 'Profil'},
];

/// [buildPage] for pages inside the ShellRoute: Android back on a page with
/// nothing to pop goes to the signed-in user's dashboard instead of closing
/// the app. It wraps each page (not the shell) so Android sees that the
/// framework handles back on that page.
CustomTransitionPage<T> _shellPage<T>({
  required LocalKey key,
  required Widget child,
  required PageStyle style,
}) {
  return buildPage<T>(key: key, child: _ShellBack(child: child), style: style);
}

class _ShellBack extends StatelessWidget {
  const _ShellBack({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return BackToHome(home: context.watch<AuthProvider>().dashboardRoute, child: child);
  }
}
