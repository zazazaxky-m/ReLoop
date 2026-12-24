import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/auth_provider.dart';
import '../../core/models.dart';
import '../../shared/widgets/quick_action.dart';
import '../../shared/widgets/reloop_logo.dart';
import '../../theme/colors.dart';
import '../../theme/dimens.dart';
import '../../theme/icons.dart';

class AdminShell extends StatelessWidget {
  const AdminShell({super.key, required this.child, required this.title, this.actions, this.floatingActionButton});

  final Widget child;
  final String title;
  final List<Widget>? actions;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    final location = GoRouterState.of(context).matchedLocation;
    final superadmin = user?.role == AppRole.SUPERADMIN;
    final desktopItems = superadmin ? _superadminDesktop : _adminDesktop;
    final mobileItems = superadmin ? _superadminMobile : _adminMobile;

    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 840;
        final navigation = _DesktopNavigation(
          user: user,
          items: desktopItems,
          location: location,
          onLogout: auth.logout,
          compact: constraints.maxWidth < 1160,
        );

        return Scaffold(
          appBar: AppBar(
            toolbarHeight: desktop ? 64 : 56,
            titleSpacing: 18,
            title: Row(
              children: [
                if (!desktop) ...[
                  const ReLoopLogo(compact: true, height: 30),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: desktop ? 17 : 16,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.25,
                        ),
                      ),
                      if (desktop)
                        Text(
                          user?.role.label ?? 'ReLoop',
                          style: TextStyle(
                            color: context.reloopMuted,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              ...?actions,
              IconButton(
                tooltip: 'Notifikasi',
                icon: const Icon(ReLoopIcons.notification),
                onPressed: () => context.push('/notifications'),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () => context.push('/profile'),
                  child: CircleAvatar(
                    radius: 18,
                    backgroundColor: context.reloopBrandSoftStrong,
                    child: Text(
                      user?.name.isNotEmpty == true
                          ? user!.name[0].toUpperCase()
                          : '?',
                      style: TextStyle(
                        color: context.reloopBrandText,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: Row(
            children: [
              if (desktop)
                SizedBox(
                  width: constraints.maxWidth < 1160 ? 92 : 270,
                  child: navigation,
                ),
              if (desktop)
                VerticalDivider(width: 1, color: context.reloopBorder),
              Expanded(
                child: desktop ? child : SafeArea(bottom: false, child: child),
              ),
            ],
          ),
          bottomNavigationBar: desktop
              ? null
              : _ManagementBottomBar(items: mobileItems, location: location),
          floatingActionButton: floatingActionButton,
        );
      },
    );
  }
}

class _ManagementBottomBar extends StatelessWidget {
  const _ManagementBottomBar({required this.items, required this.location});

  final List<_AdminNavItem> items;
  final String location;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    var selected = items.indexWhere(
      (item) =>
          location == item.route ||
          (item.route != '/admin' &&
              item.route != '/superadmin' &&
              location.startsWith(item.route)),
    );
    if (selected < 0) selected = items.length - 1;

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
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            for (var i = 0; i < items.length; i++)
              Expanded(
                child: _BottomItem(item: items[i], active: selected == i),
              ),
          ],
        ),
      ),
    );
  }
}

class _BottomItem extends StatelessWidget {
  const _BottomItem({required this.item, required this.active});
  final _AdminNavItem item;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () {
        if (item.route == '__more__') {
          final isSuper = context.read<AuthProvider>().user?.role == AppRole.SUPERADMIN;
          showAdminMoreBottomSheet(context, isSuper);
        } else if (!active) {
          context.go(item.route);
        }
      },
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            // Same pill as the user bar; a 42px-tall active icon overflowed
            // the 60px bar by a pixel at the default text size.
            width: active ? 42 : 36,
            height: 34,
            decoration: BoxDecoration(
              color: active ? context.reloopBrandSoft : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              item.icon,
              size: 22,
              color: active ? context.reloopBrandText : context.reloopMuted,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            item.shortLabel ?? item.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active ? context.reloopBrandText : context.reloopMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _DesktopNavigation extends StatelessWidget {
  const _DesktopNavigation({
    required this.user,
    required this.items,
    required this.location,
    required this.onLogout,
    required this.compact,
  });

  final CurrentUser? user;
  final List<_AdminNavItem> items;
  final String location;
  final VoidCallback onLogout;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: context.reloopSurface,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 22 : 20,
                18,
                compact ? 22 : 20,
                16,
              ),
              child: compact
                  ? const ReLoopLogo(compact: true, height: 40)
                  : const Align(
                      alignment: Alignment.centerLeft,
                      child: ReLoopLogo(height: 38),
                    ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12),
                children: [
                  for (final item in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: _DesktopTile(
                        item: item,
                        compact: compact,
                        active:
                            location == item.route ||
                            (item.route != '/admin' &&
                                item.route != '/superadmin' &&
                                location.startsWith(item.route)),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: ListTile(
                minTileHeight: 48,
                leading: Icon(
                  ReLoopIcons.logOut,
                  color: ReLoopColors.danger,
                  size: 20,
                ),
                title: compact
                    ? null
                    : Text(
                        'Keluar',
                        style: TextStyle(
                          color: ReLoopColors.danger,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                onTap: onLogout,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DesktopTile extends StatelessWidget {
  const _DesktopTile({
    required this.item,
    required this.compact,
    required this.active,
  });

  final _AdminNavItem item;
  final bool compact;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: compact ? item.label : '',
      child: ListTile(
        minTileHeight: 48,
        contentPadding: EdgeInsets.symmetric(
          horizontal: compact ? 12 : 14,
          vertical: 2,
        ),
        leading: Icon(
          item.icon,
          size: 20,
          color: active ? context.reloopBrandText : context.reloopMuted,
        ),
        title: compact
            ? null
            : Text(
                item.label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  color: active
                      ? context.reloopBrandText
                      : context.reloopForeground,
                ),
              ),
        selected: active,
        selectedTileColor: context.reloopBrandSoft,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        onTap: () {
          if (!active) context.go(item.route);
        },
      ),
    );
  }
}

class _AdminNavItem {
  const _AdminNavItem(this.label, this.icon, this.route, {this.shortLabel});
  final String label;
  final IconData icon;
  final String route;
  final String? shortLabel;
}

const _adminMobile = [
  _AdminNavItem(
    'Dashboard',
    ReLoopIcons.dashboard,
    '/admin',
    shortLabel: 'Beranda',
  ),
  _AdminNavItem('Mesin', ReLoopIcons.machine, '/admin/machines'),
  _AdminNavItem('Pickup', ReLoopIcons.pickup, '/admin/pickups'),
  _AdminNavItem('Lainnya', ReLoopIcons.menu, '__more__'),
];

const _superadminMobile = [
  _AdminNavItem(
    'Dashboard',
    ReLoopIcons.dashboard,
    '/superadmin',
    shortLabel: 'Beranda',
  ),
  _AdminNavItem(
    'Organisasi',
    ReLoopIcons.organization,
    '/superadmin/organizations',
    shortLabel: 'Org',
  ),
  _AdminNavItem('Mesin', ReLoopIcons.machine, '/superadmin/machines'),
  _AdminNavItem('Lainnya', ReLoopIcons.menu, '__more__'),
];

/// Every screen the bottom bar does not already show, grouped by what it is for.
const _adminMenu = [
  _AdminMenuSection('Operasional', [
    _AdminNavItem('Campaign', ReLoopIcons.campaign, '/admin/campaigns'),
    _AdminNavItem('Trip & Trash Bag', ReLoopIcons.trip, '/admin/trips'),
    _AdminNavItem('Jenis & Tarif', ReLoopIcons.wasteType, '/admin/waste-types'),
    _AdminNavItem('Laporan', ReLoopIcons.report, '/admin/reports'),
  ]),
  _AdminMenuSection('Mitra', [
    _AdminNavItem('Mitra Pengepul', ReLoopIcons.partner, '/admin/partners'),
    _AdminNavItem('Travel Agent', ReLoopIcons.travelAgent, '/admin/travel-agents'),
    _AdminNavItem('Kepatuhan', ReLoopIcons.compliance, '/admin/compliance'),
  ]),
  _AdminMenuSection('Akun', _accountItems),
];

const _superadminMenu = [
  _AdminMenuSection('Pengelolaan', [
    _AdminNavItem('Pengguna', ReLoopIcons.users, '/superadmin/users'),
    _AdminNavItem('Kemitraan', ReLoopIcons.partner, '/superadmin/partnerships'),
    _AdminNavItem('Wilayah', ReLoopIcons.region, '/superadmin/regions'),
    _AdminNavItem('Jenis & Tarif', ReLoopIcons.wasteType, '/superadmin/waste-types'),
  ]),
  _AdminMenuSection('Keuangan', [
    _AdminNavItem('Pencairan', ReLoopIcons.redemption, '/superadmin/redemptions'),
    _AdminNavItem('Rekonsiliasi', ReLoopIcons.reconciliation, '/superadmin/reconciliation'),
    _AdminNavItem('Laporan', ReLoopIcons.report, '/superadmin/reports'),
  ]),
  _AdminMenuSection('Sistem', [
    _AdminNavItem('Log Keamanan', ReLoopIcons.securityAlert, '/superadmin/security'),
    _AdminNavItem('Audit Log', ReLoopIcons.audit, '/superadmin/audit'),
    _AdminNavItem('Konfigurasi', ReLoopIcons.settings, '/superadmin/config'),
  ]),
  _AdminMenuSection('Akun', _accountItems),
];

const _accountItems = [
  _AdminNavItem('Keamanan Akun', ReLoopIcons.accountSecurity, '/admin/account-security'),
  _AdminNavItem('Profil', ReLoopIcons.user, '/profile'),
];

void showAdminMoreBottomSheet(BuildContext context, bool isSuper) {
  final location = GoRouterState.of(context).matchedLocation;
  final menu = isSuper ? _superadminMenu : _adminMenu;
  final titles = [
    for (final section in menu)
      for (final item in section.items) item.label,
  ];

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (index, section) in menu.indexed) ...[
              if (index > 0) const SizedBox(height: ReLoopSpacing.lg),
              Text(
                section.title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: sheetContext.reloopForeground,
                ),
              ),
              const SizedBox(height: ReLoopSpacing.sm),
              QuickActionGrid(
                fitTitles: titles,
                children: [
                  for (final item in section.items)
                    QuickAction(
                      icon: item.icon,
                      title: item.label,
                      selected: location.startsWith(item.route),
                      onTap: () {
                        Navigator.pop(sheetContext);
                        sheetContext.go(item.route);
                      },
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

class _AdminMenuSection {
  const _AdminMenuSection(this.title, this.items);
  final String title;
  final List<_AdminNavItem> items;
}

const _adminDesktop = [
  _AdminNavItem('Dashboard', ReLoopIcons.dashboard, '/admin'),
  _AdminNavItem('Mesin', ReLoopIcons.machine, '/admin/machines'),
  _AdminNavItem('Pickup', ReLoopIcons.pickup, '/admin/pickups'),
  _AdminNavItem('Campaign', ReLoopIcons.campaign, '/admin/campaigns'),
  _AdminNavItem(
    'Jenis Sampah & Tarif',
    ReLoopIcons.wasteType,
    '/admin/waste-types',
  ),
  _AdminNavItem('Mitra Pengepul', ReLoopIcons.partner, '/admin/partners'),
  _AdminNavItem('Trip & Trash Bag', ReLoopIcons.trip, '/admin/trips'),
  _AdminNavItem('Travel Agent', ReLoopIcons.travelAgent, '/admin/travel-agents'),
  _AdminNavItem('Kepatuhan', ReLoopIcons.compliance, '/admin/compliance'),
  _AdminNavItem('Laporan', ReLoopIcons.report, '/admin/reports'),
  _AdminNavItem('Keamanan Akun', ReLoopIcons.accountSecurity, '/admin/account-security'),
  _AdminNavItem('Profil', ReLoopIcons.user, '/profile'),
];

const _superadminDesktop = [
  _AdminNavItem('Dashboard', ReLoopIcons.dashboard, '/superadmin'),
  _AdminNavItem(
    'Organisasi',
    ReLoopIcons.organization,
    '/superadmin/organizations',
  ),
  _AdminNavItem('Mesin', ReLoopIcons.machine, '/superadmin/machines'),
  _AdminNavItem('Pengguna', ReLoopIcons.users, '/superadmin/users'),
  _AdminNavItem(
    'Kemitraan',
    ReLoopIcons.partner,
    '/superadmin/partnerships',
  ),
  _AdminNavItem(
    'Pencairan',
    ReLoopIcons.redemption,
    '/superadmin/redemptions',
  ),
  _AdminNavItem(
    'Rekonsiliasi',
    ReLoopIcons.reconciliation,
    '/superadmin/reconciliation',
  ),
  _AdminNavItem('Log Keamanan', ReLoopIcons.securityAlert, '/superadmin/security'),
  _AdminNavItem('Wilayah', ReLoopIcons.region, '/superadmin/regions'),
  _AdminNavItem(
    'Jenis Sampah & Tarif',
    ReLoopIcons.wasteType,
    '/superadmin/waste-types',
  ),
  _AdminNavItem('Konfigurasi', ReLoopIcons.settings, '/superadmin/config'),
  _AdminNavItem('Audit Log', ReLoopIcons.audit, '/superadmin/audit'),
  _AdminNavItem('Laporan', ReLoopIcons.report, '/superadmin/reports'),
  _AdminNavItem('Keamanan Akun', ReLoopIcons.accountSecurity, '/admin/account-security'),
  _AdminNavItem('Profil', ReLoopIcons.user, '/profile'),
];
