import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ARIKE/app/di/injection_container.dart';
import 'package:ARIKE/features/auth/domain/entities/auth_entities.dart';
import 'package:ARIKE/features/customers/domain/entities/customer_entities.dart';
import 'package:ARIKE/features/customers/presentation/bloc/customer_list_bloc.dart';
import 'package:ARIKE/features/customers/presentation/widgets/desktop_customer_list_view.dart';
import 'package:ARIKE/features/expenses/domain/entities/expense_entities.dart';
import 'package:ARIKE/features/expenses/domain/services/expense_filter.dart';
import 'package:ARIKE/features/expenses/presentation/bloc/expenses_bloc.dart';
import 'package:ARIKE/features/expenses/presentation/widgets/desktop_expenses_view.dart';
import 'package:ARIKE/features/inventory/domain/entities/inventory_entities.dart';
import 'package:ARIKE/features/inventory/domain/entities/product_pricing_entities.dart';
import 'package:ARIKE/features/inventory/presentation/bloc/product_list_bloc.dart';
import 'package:ARIKE/features/inventory/presentation/widgets/desktop_product_list_view.dart';
import 'package:ARIKE/features/procurement/presentation/widgets/procurement_price_update_dialog.dart';
import 'package:ARIKE/features/sales/domain/entities/sale_entities.dart';
import 'package:ARIKE/features/sales/presentation/bloc/sale_list_bloc.dart';
import 'package:ARIKE/features/sales/presentation/widgets/desktop_sale_list_view.dart';
import 'package:ARIKE/features/stock_transfer/data/utils/stock_transfer_qr_payload.dart';
import 'package:ARIKE/features/stock_transfer/domain/entities/stock_transfer.dart';
import 'package:ARIKE/features/stock_transfer/domain/repositories/stock_transfer_repository.dart';
import 'package:ARIKE/features/stock_transfer/presentation/pages/stock_transfer_qr_scan_page.dart';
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

class _StubStockTransferRepository implements StockTransferRepository {
  @override
  Future<StockTransferQrReceiveIntent> resolveQrReceiveIntent({
    required String rawPayload,
    required int destinationShopId,
  }) async {
    throw UnimplementedError();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await sl.reset();
    SharedPreferences.setMockInitialValues({});
    await initDependencies();
  });

  tearDown(() async {
    await sl.reset();
  });

  group('ExpenseFilterCriteria & DesktopExpensesView filtered PDF export', () {
    final expenses = [
      const Expense(
        id: 1,
        shopId: 1,
        categoryId: 10,
        categoryName: 'Transport',
        title: 'Carburant Livraison',
        amount: 15000,
        expenseDate: 1700000000000,
        paymentMethod: ExpensePaymentMethod.cash,
        createdBy: 1,
        supplier: 'Station Oryx',
        invoiceNumber: 'FAC-101',
        repeatSchedule: ExpenseRepeatSchedule.none,
        status: ExpenseStatus.validated,
        createdAt: 1700000000000,
        updatedAt: 1700000000000,
      ),
      const Expense(
        id: 2,
        shopId: 1,
        categoryId: 20,
        categoryName: 'Loyer',
        title: 'Loyer Boutique',
        amount: 120000,
        expenseDate: 1700100000000,
        paymentMethod: ExpensePaymentMethod.transfer,
        createdBy: 1,
        supplier: 'SCI Immo',
        invoiceNumber: 'LOY-02',
        repeatSchedule: ExpenseRepeatSchedule.monthly,
        status: ExpenseStatus.pending,
        createdAt: 1700100000000,
        updatedAt: 1700100000000,
      ),
    ];

    test('applyExpenseFilterAndSort filters by search, payment, status & sorts', () {
      final bySupplier = applyExpenseFilterAndSort(
        expenses,
        const ExpenseFilterCriteria(query: 'oryx'),
      );
      expect(bySupplier.map((e) => e.id).toList(), [1]);

      final byPayment = applyExpenseFilterAndSort(
        expenses,
        const ExpenseFilterCriteria(paymentMethod: ExpensePaymentMethod.transfer),
      );
      expect(byPayment.map((e) => e.id).toList(), [2]);

      final sortedAsc = applyExpenseFilterAndSort(
        expenses,
        const ExpenseFilterCriteria(sortColumn: 2, sortAscending: true),
      );
      expect(sortedAsc.map((e) => e.id).toList(), [1, 2]);
    });

    testWidgets('DesktopExpensesView exports only filtered expenses to PDF', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      List<Expense>? exported;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DesktopExpensesView(
              session: _testSession,
              state: ExpensesState(
                status: ExpensesStatus.loaded,
                expenses: expenses,
              ),
              canCreate: true,
              onRefresh: () async {},
              onOpenForm: () {},
              onOpenCategories: () {},
              onExportPdf: (list) => exported = list,
              onOpenDetail: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'Carburant');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Export PDF'));
      await tester.pumpAndSettle();

      expect(exported, isNotNull);
      expect(exported!.length, 1);
      expect(exported!.first.id, 1);
    });
  });

  group('ProcurementBatchPriceUpdateDialog P1 batch flow', () {
    testWidgets('validates multiple price changes in one summary dialog', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      List<ProcurementPriceDecision>? result;

      const changes = [
        ProcurementCostChange(
          productId: 101,
          productName: 'Ciment CPJ 45',
          currentPriceSell: 4500,
          previousUnitCost: 3500,
          newUnitCost: 3800,
          pricingMode: ProductPricingMode.fixedMargin,
          marginValue: 1000,
        ),
        ProcurementCostChange(
          productId: 102,
          productName: 'Fer 12mm',
          currentPriceSell: 6000,
          previousUnitCost: 4800,
          newUnitCost: 5200,
          pricingMode: ProductPricingMode.manual,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    result = await ProcurementBatchPriceUpdateDialog.show(
                      context,
                      changes: changes,
                    );
                  },
                  child: const Text('Ouvrir'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Ouvrir'));
      await tester.pumpAndSettle();

      expect(find.text('Ciment CPJ 45'), findsOneWidget);
      expect(find.text('Fer 12mm'), findsOneWidget);

      await tester.tap(find.text('Conserver tous'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tout valider'));
      await tester.pumpAndSettle();

      expect(result, isNotNull);
      expect(result!.length, 2);
      expect(
        result!.every((d) => d.type == ProcurementPriceDecisionType.keepCurrent),
        isTrue,
      );
    });
  });

  group('StockTransferQrScanPage Windows manual fallback', () {
    testWidgets('resolves transfer manually by reference without camera', (
      tester,
    ) async {
      StockTransferQrReceiveIntent? returned;
      const transfer = StockTransfer(
        id: 42,
        reference: 'TRF-2026-0099',
        sourceShopId: 1,
        destinationShopId: 2,
        sourceShopName: 'Dépôt Central',
        destinationShopName: 'Boutique Test',
        status: StockTransferStatus.shipped,
        createdBy: 1,
        createdAt: 1700000000000,
        updatedAt: 1700000000000,
        items: [
          StockTransferItem(
            id: 10,
            transferId: 42,
            sourceProductId: 5,
            productName: 'Carreau Blanc',
            quantityRequested: 5,
            quantityShipped: 5,
            quantityReceived: 0,
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    returned = await Navigator.of(context)
                        .push<StockTransferQrReceiveIntent>(
                      MaterialPageRoute(
                        builder: (_) => StockTransferQrScanPage(
                          repository: _StubStockTransferRepository(),
                          shopId: 2,
                          receivableTransfers: const [transfer],
                        ),
                      ),
                    );
                  },
                  child: const Text('Scan'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Scan'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'TRF-2026-0099');
      await tester.tap(find.text('Valider'));
      await tester.pumpAndSettle();

      expect(returned, isNotNull);
      expect(returned!.transferId, 42);
      expect(returned!.reference, 'TRF-2026-0099');
      expect(returned!.quantitiesByItemId[10], 5);
    });
  });

  group('DesktopSaleListView File Caisse & Finalisées filter chips', () {
    testWidgets('filters pending/processing with File Caisse chip and completed with Finalisées chip', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      const sales = [
        SaleListRow(
          id: 1,
          receiptNumber: 'V-PENDING',
          saleType: SaleType.standard,
          totalAmount: 5000,
          status: SaleStatus.pending,
          createdAt: 1700000003000,
        ),
        SaleListRow(
          id: 2,
          receiptNumber: 'V-PROC',
          saleType: SaleType.standard,
          totalAmount: 8000,
          status: SaleStatus.processing,
          createdAt: 1700000002000,
        ),
        SaleListRow(
          id: 3,
          receiptNumber: 'V-DONE',
          saleType: SaleType.standard,
          totalAmount: 12000,
          status: SaleStatus.completed,
          createdAt: 1700000001000,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DesktopSaleListView(
              session: _testSession,
              state: const SaleListState(
                status: SaleListStatus.loaded,
                sales: sales,
              ),
              searchController: TextEditingController(),
              onSearchChanged: (_) {},
              onClearSearch: () {},
              onRefresh: () async {},
              onNewSale: () {},
              onQuickSale: () {},
              onSaleTap: (_) {},
              canCreate: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('File Caisse (2)'));
      await tester.pumpAndSettle();

      expect(find.text('V-PENDING'), findsOneWidget);
      expect(find.text('V-PROC'), findsOneWidget);
      expect(find.text('V-DONE'), findsNothing);

      await tester.tap(find.text('File Caisse (2)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Finalisées'));
      await tester.pumpAndSettle();

      expect(find.text('V-DONE'), findsOneWidget);
      expect(find.text('V-PENDING'), findsNothing);
    });
  });

  group('Desktop table column header sorting', () {
    testWidgets('DesktopCustomerListView triggers sort callback on header tap', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      CustomerSort? sortedBy;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DesktopCustomerListView(
              session: _testSession,
              state: const CustomerListState(
                status: CustomerListStatus.ready,
                customers: [
                  Customer(id: 1, shopId: 1, name: 'Ali', balanceDue: 2500),
                ],
              ),
              searchController: TextEditingController(),
              onSearchChanged: (_) {},
              onClearSearch: () {},
              onRefresh: () async {},
              onNewCustomer: () {},
              onCustomerTap: (_) {},
              onDebtFilterToggled: (_) {},
              onSortSelected: (sort) => sortedBy = sort,
              canWrite: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('SOLDE DÛ (CRÉANCE)'));
      await tester.pumpAndSettle();
      expect(sortedBy, CustomerSort.debt);
    });

    testWidgets('DesktopProductListView triggers sort callback on header tap', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      ProductSort? sortedBy;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DesktopProductListView(
              session: _testSession,
              state: const ProductListState(
                status: ProductListStatus.loaded,
                products: [
                  Product(
                    id: 1,
                    shopId: 1,
                    categoryId: 1,
                    name: 'Ciment',
                    quantityInStock: 10,
                    alertThreshold: 2,
                    priceSell: 4500,
                    isArchived: false,
                    isLowStock: false,
                  ),
                ],
              ),
              searchController: TextEditingController(),
              onSearchChanged: (_) {},
              onClearSearch: () {},
              onRefresh: () async {},
              onNewProduct: () {},
              onManageCategories: () {},
              onProductTap: (_) {},
              onCategorySelected: (_) {},
              onLowStockToggled: (_) {},
              onSortSelected: (sort) => sortedBy = sort,
              canWrite: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('PRIX UNITAIRE'));
      await tester.pumpAndSettle();
      expect(sortedBy, ProductSort.priceDesc);
    });
  });
}
