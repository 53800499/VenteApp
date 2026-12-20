import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ARIKE/app/di/injection_container.dart';
import 'package:ARIKE/app/theme/app_colors.dart';
import 'package:ARIKE/shared/components/action_feedback.dart';
import 'package:ARIKE/features/auth/domain/entities/auth_entities.dart';
import 'package:ARIKE/features/customers/domain/entities/customer_entities.dart';
import 'package:ARIKE/features/customers/presentation/bloc/customer_list_bloc.dart';
import 'package:ARIKE/features/customers/presentation/widgets/desktop_customer_list_view.dart';
import 'package:ARIKE/features/dashboard/domain/entities/dashboard_entities.dart';
import 'package:ARIKE/features/dashboard/presentation/widgets/desktop_dashboard_view.dart';
import 'package:ARIKE/features/dashboard/presentation/widgets/desktop_sidebar.dart';
import 'package:ARIKE/features/dashboard/presentation/widgets/recent_sales_list.dart';
import 'package:ARIKE/features/dashboard/presentation/models/sidebar_destination.dart';
import 'package:ARIKE/features/notifications/domain/entities/notification_entities.dart';
import 'package:ARIKE/features/notifications/domain/repositories/notification_repository.dart';
import 'package:ARIKE/features/notifications/domain/usecases/notification_usecases.dart';
import 'package:ARIKE/features/notifications/presentation/pages/notification_settings_page.dart';
import 'package:ARIKE/features/sales_analysis/domain/entities/sales_analysis_entities.dart';
import 'package:ARIKE/features/sales_analysis/presentation/widgets/sales_trend_chart.dart';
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

class _FakeNotificationRepository implements NotificationRepository {
  @override
  Future<NotificationPreferences> getPreferences({required int shopId}) async {
    return const NotificationPreferences(
      enableStockAlerts: true,
      enableDebtReminders: true,
      debtReminderDays: 7,
      enableDailySummary: true,
      dailySummaryTime: '19:30',
      enableBackupReminder: true,
      enableGoodDayAlert: false,
      defaultAlertThreshold: 5,
    );
  }

  @override
  Future<NotificationPreferences> updatePreferences({
    required int shopId,
    required UpdateNotificationSettingsInput input,
  }) async {
    return getPreferences(shopId: shopId);
  }

  @override
  Future<NotificationFeed> getPendingFeed({required int shopId}) {
    throw UnimplementedError();
  }

  @override
  Future<DebtReminderQuota> ackDebtReminders({
    required int shopId,
    required int count,
  }) {
    throw UnimplementedError();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await sl.reset();
    SharedPreferences.setMockInitialValues({});
    await initDependencies();
    sl.allowReassignment = true;
  });

  tearDown(() async {
    await sl.reset();
  });

  group('Dashboard drill-downs on recent sales', () {
    const sampleSale = DashboardRecentSale(
      id: 42,
      totalAmount: 25000,
      createdAt: 1700000000000,
      customerName: 'Amina',
      paymentMode: 'cash',
    );

    testWidgets('RecentSalesList calls onSaleTap when clicked', (tester) async {
      DashboardRecentSale? tapped;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RecentSalesList(
              sales: const [sampleSale],
              onSaleTap: (sale) => tapped = sale,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.chevron_right), findsOneWidget);
      await tester.tap(find.textContaining('Amina'));
      await tester.pumpAndSettle();

      expect(tapped, isNotNull);
      expect(tapped!.id, 42);
    });

    testWidgets('DesktopDashboardView calls onRecentSaleTap on row click', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      DashboardRecentSale? tappedSale;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DesktopDashboardView(
              session: _testSession,
              data: const DashboardData(
                shopId: 1,
                date: '18 déc. 2026',
                kpis: DashboardKpis(
                  totalRevenue: 25000,
                  saleCount: 1,
                  lowStockCount: 0,
                  debtorCount: 0,
                ),
                recentSales: [sampleSale],
                generatedAt: 1700000000000,
              ),
              isRefreshing: false,
              onRefresh: () async {},
              onRecentSaleTap: (sale) => tappedSale = sale,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('#42'));
      await tester.pumpAndSettle();

      expect(tappedSale, isNotNull);
      expect(tappedSale!.id, 42);
    });
  });

  group('SalesTrendChart', () {
    const trends = SalesTrendSummary(
      totalRevenue: 270000,
      totalSaleCount: 14,
      points: [
        SalesTrendPoint(
          bucketStartMs: 1700000000000,
          label: 'Lun',
          revenue: 50000,
          saleCount: 3,
          quantitySold: 5,
        ),
        SalesTrendPoint(
          bucketStartMs: 1700086400000,
          label: 'Mar',
          revenue: 150000,
          saleCount: 7,
          quantitySold: 12,
        ),
        SalesTrendPoint(
          bucketStartMs: 1700172800000,
          label: 'Mer',
          revenue: 70000,
          saleCount: 4,
          quantitySold: 6,
        ),
      ],
    );

    testWidgets('highlights peak interval and switches active point on tap', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: SalesTrendChart(trends: trends),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Mar · 150 000 FCFA'), findsOneWidget);

      await tester.tap(find.text('Lun'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Lun · 50 000 FCFA'), findsOneWidget);
    });
  });

  group('Direct customer call & clean notification copy', () {
    testWidgets('DesktopCustomerListView shows call icon only with phone', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DesktopCustomerListView(
              session: _testSession,
              state: const CustomerListState(
                status: CustomerListStatus.ready,
                customers: [
                  Customer(
                    id: 1,
                    shopId: 1,
                    name: 'Client Joignable',
                    phone: '+2290197000000',
                    balanceDue: 0,
                  ),
                  Customer(
                    id: 2,
                    shopId: 1,
                    name: 'Client Sans Numéro',
                    balanceDue: 5000,
                  ),
                ],
              ),
              searchController: TextEditingController(),
              onSearchChanged: (_) {},
              onClearSearch: () {},
              onRefresh: () async {},
              onNewCustomer: () {},
              onCustomerTap: (_) {},
              onDebtFilterToggled: (_) {},
              onSortSelected: (_) {},
              canWrite: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.call_outlined), findsOneWidget);
    });

    testWidgets('NotificationSettingsPage contains no internal spec codes', (
      tester,
    ) async {
      ensureNotificationsDependencies();
      final repo = _FakeNotificationRepository();
      sl.registerSingleton<GetNotificationPreferences>(
        GetNotificationPreferences(repo),
      );
      sl.registerSingleton<UpdateNotificationPreferences>(
        UpdateNotificationPreferences(repo),
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: NotificationSettingsPage(session: _testSession),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Stock faible'), findsOneWidget);
      expect(find.text('Rappels de dette'), findsOneWidget);
      expect(find.textContaining('N-0'), findsNothing);
      expect(find.textContaining('RG-NOTIF'), findsNothing);
    });
  });

  group('DesktopSidebar shortcut harmonization', () {
    testWidgets('shows F2 shortcut on Nouvelle Vente instead of F1', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      var pressed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DesktopSidebar(
              session: _testSession,
              activeDestination: SidebarDestination.dashboard,
              onDestinationSelected: (_) {},
              onNewSale: () => pressed = true,
              useFxPrimary: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Nouvelle Vente'), findsOneWidget);
      expect(find.text('F2'), findsOneWidget);
      expect(find.text('F1'), findsNothing);

      await tester.tap(find.text('Nouvelle Vente'));
      await tester.pumpAndSettle();
      expect(pressed, isTrue);
    });
  });

  group('ActionFeedback unified green success toast', () {
    testWidgets('uses AppColors.success floating SnackBar with check icon', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => ActionFeedback.showSuccessToast(
                  context,
                  'Opération enregistrée avec succès.',
                ),
                child: const Text('Déclencher'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Déclencher'));
      await tester.pump();

      final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(snackBar.backgroundColor, AppColors.success);
      expect(snackBar.behavior, SnackBarBehavior.floating);
      expect(snackBar.showCloseIcon, isTrue);
      expect(find.byIcon(Icons.check_circle_outline_rounded), findsOneWidget);
      expect(find.text('Opération enregistrée avec succès.'), findsOneWidget);
    });
  });
}
