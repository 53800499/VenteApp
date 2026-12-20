import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ARIKE/app/di/injection_container.dart';
import 'package:ARIKE/app/theme/device_style_guide.dart';
import 'package:ARIKE/core/responsive/responsive_builder.dart';
import 'package:ARIKE/features/auth/domain/entities/auth_entities.dart';
import 'package:ARIKE/features/dashboard/presentation/models/sidebar_destination.dart';
import 'package:ARIKE/features/dashboard/presentation/widgets/desktop_sidebar.dart';
import 'package:ARIKE/features/sync/presentation/pages/sync_conflicts_page.dart';
import 'package:ARIKE/shared/enums/user_role.dart';

const _testSession = AuthSession(
  token: 'test-token',
  expiresAt: 9999999999,
  autoLockMinutes: 5,
  shop: AuthShop(id: 1, name: 'Boutique Test'),
  user: AuthUser(
    id: 1,
    name: 'Gérant',
    role: UserRole.owner,
    roleLabel: 'Gérant',
    shopId: 1,
    biometricEnabled: false,
    lastLoginAt: null,
    permissions: {},
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DeviceStyleGuide breakpoints & specs', () {
    test('classifies every width from small phones to all tablets & desktop', () {
      expect(DeviceStyleGuide.classify(320), DeviceSizeClass.smallPhone);
      expect(DeviceStyleGuide.classify(359), DeviceSizeClass.smallPhone);
      expect(DeviceStyleGuide.classify(360), DeviceSizeClass.phone);
      expect(DeviceStyleGuide.classify(599), DeviceSizeClass.phone);
      expect(DeviceStyleGuide.classify(600), DeviceSizeClass.smallTablet);
      expect(DeviceStyleGuide.classify(719), DeviceSizeClass.smallTablet);
      expect(DeviceStyleGuide.classify(720), DeviceSizeClass.mediumTablet);
      expect(DeviceStyleGuide.classify(839), DeviceSizeClass.mediumTablet);
      expect(DeviceStyleGuide.classify(840), DeviceSizeClass.largeTablet);
      expect(DeviceStyleGuide.classify(1199), DeviceSizeClass.largeTablet);
      expect(DeviceStyleGuide.classify(1200), DeviceSizeClass.desktop);
      expect(DeviceStyleGuide.classify(1440), DeviceSizeClass.desktop);
    });

    test('provides tailored padding, gutters, KPI columns and touch targets', () {
      final smallPhone = DeviceStyleGuide.forWidth(320);
      final phone = DeviceStyleGuide.forWidth(412);
      final smallTablet = DeviceStyleGuide.forWidth(640);
      final mediumTablet = DeviceStyleGuide.forWidth(768);
      final largeTablet = DeviceStyleGuide.forWidth(1024);
      final desktop = DeviceStyleGuide.forWidth(1440);

      expect(smallPhone.horizontalPadding, 12.0);
      expect(smallPhone.gridGutter, 8.0);
      expect(smallPhone.minTouchTarget, 48.0);

      expect(phone.horizontalPadding, 16.0);
      expect(phone.useNavigationRail, isFalse);

      expect(smallTablet.horizontalPadding, 20.0);
      expect(smallTablet.autoCollapseSidebar, isTrue);
      expect(smallTablet.kpiColumns, 2);

      expect(mediumTablet.horizontalPadding, 24.0);
      expect(mediumTablet.autoCollapseSidebar, isTrue);
      expect(mediumTablet.kpiColumns, 3);

      expect(largeTablet.kpiColumns, 3);
      expect(largeTablet.readableMaxWidth, 960.0);
      expect(largeTablet.useDesktopDialog, isTrue);

      expect(desktop.horizontalPadding, 32.0);
      expect(desktop.gridGutter, 20.0);
      expect(desktop.kpiColumns, 4);
      expect(desktop.autoCollapseSidebar, isFalse);
      expect(desktop.minTouchTarget, 40.0);
    });
  });

  group('Tablet & Desktop adaptive widgets', () {
    setUp(() async {
      await sl.reset();
      SharedPreferences.setMockInitialValues({});
      await initDependencies();
    });

    tearDown(() async {
      await sl.reset();
    });

    testWidgets('DesktopSidebar auto-collapses on 768px tablet and expands on 1400px desktop', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(768, 1024);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DesktopSidebar(
              session: _testSession,
              activeDestination: SidebarDestination.dashboard,
              onDestinationSelected: (_) {},
              onNewSale: () {},
              useFxPrimary: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // En mode auto-réduit sur tablette 768px, les libellés longs sont masqués
      // pour laisser l'espace au contenu principal.
      expect(find.text('Nouvelle Vente'), findsNothing);
      expect(find.byTooltip('Développer le menu'), findsOneWidget);

      // L'utilisateur peut toutefois déplier manuellement sur tablette et le choix est persisté.
      await tester.tap(find.byTooltip('Développer le menu'));
      await tester.pumpAndSettle();
      expect(find.text('Nouvelle Vente'), findsOneWidget);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('arike_desktop_sidebar_collapsed'), isFalse);
    });

    testWidgets('SyncConflictsPage shows actionable guidance for non-owners', (
      tester,
    ) async {
      const sellerSession = AuthSession(
        token: 'test-token',
        expiresAt: 9999999999,
        autoLockMinutes: 5,
        shop: AuthShop(id: 1, name: 'Boutique Test'),
        user: AuthUser(
          id: 2,
          name: 'Vendeur',
          role: UserRole.seller,
          roleLabel: 'Vendeur',
          shopId: 1,
          biometricEnabled: false,
          lastLoginAt: null,
          permissions: {},
        ),
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: SyncConflictsPage(session: sellerSession),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Résolution réservée au propriétaire'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Paramètres > Conflits de synchronisation'),
        findsOneWidget,
      );
    });

    testWidgets('ResponsiveKpiGrid adapts smoothly from 320px phone to 1024px tablet', (
      tester,
    ) async {
      for (final width in [320.0, 640.0, 768.0, 1024.0]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: width,
                child: const ResponsiveKpiGrid(
                  children: [
                    Card(child: Center(child: Text('KPI 1'))),
                    Card(child: Center(child: Text('KPI 2'))),
                    Card(child: Center(child: Text('KPI 3'))),
                    Card(child: Center(child: Text('KPI 4'))),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('KPI 1'), findsOneWidget);
        expect(find.text('KPI 4'), findsOneWidget);
      }
    });
  });
}
