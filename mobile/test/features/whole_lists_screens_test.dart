import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:reloop_mobile/core/api_client.dart';
import 'package:reloop_mobile/core/auth_provider.dart';
import 'package:reloop_mobile/core/models.dart';
import 'package:reloop_mobile/features/admin/admin_campaigns_screen.dart';
import 'package:reloop_mobile/features/admin/admin_machines_screen.dart';
import 'package:reloop_mobile/features/admin/admin_partners_screen.dart';
import 'package:reloop_mobile/features/admin/admin_pickups_screen.dart';
import 'package:reloop_mobile/features/admin/admin_travel_agents_screen.dart';
import 'package:reloop_mobile/features/admin/admin_trips_screen.dart';
import 'package:reloop_mobile/features/admin/admin_waste_types_screen.dart';
import 'package:reloop_mobile/features/dashboard/pengepul_dashboard_screen.dart';
import 'package:reloop_mobile/features/pengepul/area_map_screen.dart';
import 'package:reloop_mobile/features/pickup/pickup_screen.dart';
import 'package:reloop_mobile/features/superadmin/superadmin_organizations_screen.dart';
import 'package:reloop_mobile/features/superadmin/superadmin_regions_screen.dart';
import 'package:reloop_mobile/features/superadmin/superadmin_resource_screen.dart';
import 'package:reloop_mobile/features/superadmin/superadmin_users_screen.dart';
import 'package:reloop_mobile/features/trash_bag/trash_bag_screen.dart';
import 'package:reloop_mobile/theme/app_theme.dart';

class _MockAuth extends Mock implements AuthProvider {}

/// Every list here is two pages long.
class _TwoPages extends ApiClient {
  final secondPages = <String>{};

  @override
  Future<Response> get(String path, {Map<String, dynamic>? queryParameters}) async {
    if (queryParameters?['page'] == 2) secondPages.add(path);
    return Response(
      requestOptions: RequestOptions(path: path),
      data: <String, dynamic>{'pagination': <String, dynamic>{'totalPages': 2}},
    );
  }
}

const _redemptions = SuperadminResourceScreen(
  title: 'Pencairan',
  endpoint: '/api/redemptions?queue=1',
  rootKey: 'redemptions',
  primaryFields: ['amount'],
);

/// Lists that end at the first page hide the rest without saying so.
const _screens = <(Widget, AppRole, List<String>)>[
  (AdminPickupsScreen(), AppRole.ADMIN, ['/api/pickups', '/api/machines', '/api/partnerships']),
  (AdminTripsScreen(), AppRole.ADMIN, ['/api/trips', '/api/campaigns', '/api/travel-agents', '/api/waste-types']),
  (AdminMachinesScreen(), AppRole.ADMIN, ['/api/machines']),
  (AdminPartnersScreen(), AppRole.ADMIN, ['/api/partnerships']),
  (AdminTravelAgentsScreen(), AppRole.ADMIN, ['/api/travel-agents']),
  (AdminWasteTypesScreen(), AppRole.ADMIN, ['/api/waste-types', '/api/reward-rates', '/api/campaigns']),
  (AdminCampaignsScreen(), AppRole.ADMIN, ['/api/campaigns']),
  (SuperadminUsersScreen(), AppRole.SUPERADMIN, ['/api/users', '/api/organizations']),
  (SuperadminOrganizationsScreen(), AppRole.SUPERADMIN, ['/api/organizations', '/api/regions']),
  (SuperadminRegionsScreen(), AppRole.SUPERADMIN, ['/api/regions']),
  (_redemptions, AppRole.SUPERADMIN, ['/api/redemptions']),
  (PickupScreen(), AppRole.PENGEPUL, ['/api/pickups', '/api/waste-types']),
  (PengepulDashboardScreen(), AppRole.PENGEPUL, ['/api/pickups', '/api/partnerships']),
  (AreaMapScreen(), AppRole.PENGEPUL, ['/api/partnerships', '/api/organizations']),
  (TrashBagScreen(), AppRole.USER, ['/api/trips']),
];

void main() {
  for (final (screen, role, paths) in _screens) {
    testWidgets('${screen.runtimeType} reads past the first page', (tester) async {
      final api = _TwoPages();
      final auth = _MockAuth();
      when(() => auth.user).thenReturn(CurrentUser(id: 'u1', name: 'Uji', email: 'uji@reloop.id', role: role));
      when(() => auth.hasRole(AppRole.SUPERADMIN)).thenReturn(role == AppRole.SUPERADMIN);
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          Provider<ApiClient>.value(value: api),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: GoRouter(routes: [GoRoute(path: '/', builder: (_, _) => Scaffold(body: screen))]),
        ),
      ));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(api.secondPages, containsAll(paths));
    });
  }
}
