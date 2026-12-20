import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ARIKE/app/di/injection_container.dart';
import 'package:ARIKE/app/theme/app_theme.dart';
import 'package:ARIKE/features/auth/domain/entities/auth_entities.dart';
import 'package:ARIKE/features/dashboard/presentation/models/sidebar_destination.dart';
import 'package:ARIKE/features/dashboard/presentation/widgets/desktop_sidebar.dart';
import 'package:ARIKE/features/subscription/domain/entities/subscription_details.dart';
import 'package:ARIKE/features/subscription/domain/services/subscription_controller.dart';
import 'package:ARIKE/shared/enums/permission.dart';
import 'package:ARIKE/shared/enums/user_role.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await sl.reset();
    SharedPreferences.setMockInitialValues({});
    await initDependencies();
    ensureSubscriptionDependencies();
    sl<SubscriptionController>().updateSubscription(
      SubscriptionDetails(
        planCode: 'ENTERPRISE',
        planName: 'ARIKE Entreprise',
        status: 'ACTIVE',
        startedAt: DateTime(2026, 1, 1),
        expiresAt: DateTime(2036, 1, 1),
        graceUntil: DateTime(2036, 1, 8),
        autoRenew: false,
        grantedModules: const ['ALL_MODULES'],
        capabilities: const [],
        maxUsers: 10,
        maxShops: 5,
        currentUsersCount: 1,
        currentShopsCount: 1,
        paymentHistory: const [],
      ),
    );
  });

  tearDown(() async {
    await sl.reset();
  });

  test('SidebarDestination.salesAnalysis metadata is properly configured', () {
    const dest = SidebarDestination.salesAnalysis;
    expect(dest.label(), 'Analyse des Ventes');
    expect(dest.sectionLabel, 'Modules & Commerce');
    expect(dest.icon(), Icons.analytics_outlined);
    expect(dest.activeIcon(), Icons.analytics_rounded);
    expect(dest.isSubpage, isTrue);
    expect(dest.helpArticleId, 'sales_analysis');
  });

  testWidgets(
      'DesktopSidebar displays Analyse des Ventes when user has reports permission',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final session = AuthSession(
      token: 'test-token',
      expiresAt: DateTime.now().millisecondsSinceEpoch + 600000,
      autoLockMinutes: 5,
      shop: const AuthShop(id: 1, name: 'Boutique Test'),
      user: const AuthUser(
        id: 1,
        name: 'Gérant',
        role: UserRole.owner,
        roleLabel: 'Gérant',
        shopId: 1,
        biometricEnabled: false,
        lastLoginAt: null,
        permissions: {Permission.reportsRead},
      ),
    );

    SidebarDestination? selectedDestination;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: DesktopSidebar(
            session: session,
            activeDestination: SidebarDestination.dashboard,
            onDestinationSelected: (dest) => selectedDestination = dest,
            onNewSale: () {},
            useFxPrimary: false,
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    final itemFinder = find.text('Analyse des Ventes');
    expect(itemFinder, findsOneWidget);

    await tester.ensureVisible(itemFinder);
    await tester.pumpAndSettle();
    await tester.tap(itemFinder);
    await tester.pumpAndSettle();

    expect(selectedDestination, SidebarDestination.salesAnalysis);
  });
}
