import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ARIKE/app/di/injection_container.dart';
import 'package:ARIKE/app/theme/app_theme.dart';
import 'package:ARIKE/core/theme/theme_mode_controller.dart';
import 'package:ARIKE/features/auth/domain/entities/auth_entities.dart';
import 'package:ARIKE/features/calculators/presentation/utils/calculator_form_validators.dart';
import 'package:ARIKE/features/sales/presentation/bloc/new_sale_bloc.dart';
import 'package:ARIKE/features/sales/presentation/widgets/deficit_arbitration_dialog.dart';
import 'package:ARIKE/features/settings/presentation/pages/categories/appearance_settings_page.dart';
import 'package:ARIKE/features/stock_transfer/domain/entities/stock_transfer.dart';
import 'package:ARIKE/features/stock_transfer/presentation/widgets/transfer_missing_products_dialog.dart';
import 'package:ARIKE/features/stock_transfer/presentation/widgets/transfer_resolve_discrepancy_dialog.dart';
import 'package:ARIKE/shared/enums/user_role.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ThemeModeController & AppearanceSettingsPage', () {
    setUp(() async {
      await sl.reset();
      SharedPreferences.setMockInitialValues({});
      await initDependencies();
    });

    tearDown(() async {
      await sl.reset();
    });

    test('persists and restores ThemeMode in SharedPreferences', () async {
      final prefs = await SharedPreferences.getInstance();
      final ctrl = ThemeModeController(prefs);
      expect(ctrl.themeMode, ThemeMode.light);

      await ctrl.setThemeMode(ThemeMode.dark);
      expect(ctrl.themeMode, ThemeMode.dark);
      expect(prefs.getString(ThemeModeController.keyThemeMode), 'dark');

      final reloaded = ThemeModeController(prefs);
      expect(reloaded.themeMode, ThemeMode.dark);
    });

    testWidgets('AppearanceSettingsPage toggles and persists Dark theme', (
      tester,
    ) async {
      const session = AuthSession(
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

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          home: const AppearanceSettingsPage(session: session),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Sombre'));
      await tester.tap(find.text('Sombre'));
      await tester.pumpAndSettle();

      expect(sl<ThemeModeController>().themeMode, ThemeMode.dark);
    });
  });

  group('CalculatorFormValidators comma parsing', () {
    test('normalizes French decimal comma and trims ints', () {
      expect(CalculatorFormValidators.parseDoubleNormalized('12,5'), 12.5);
      expect(CalculatorFormValidators.parseDoubleNormalized(' 0,75 '), 0.75);
      expect(CalculatorFormValidators.parseIntTrimmed(' 8 '), 8);
    });
  });

  group('NewSaleState SKU search', () {
    test('filters products by name or SKU case-insensitively', () {
      const state = NewSaleState(
        products: [
          SaleProductOption(
            id: 1,
            name: 'Ciment CPJ 45',
            sku: 'CIM-045',
            priceSell: 4500,
            quantityInStock: 20,
          ),
          SaleProductOption(
            id: 2,
            name: 'Peinture Blanche',
            sku: 'PNT-900',
            priceSell: 12000,
            quantityInStock: 5,
          ),
        ],
        searchQuery: 'cim-045',
      );

      expect(state.filteredProducts.length, 1);
      expect(state.filteredProducts.first.id, 1);
    });
  });

  group('DeficitArbitrationDialog P0 fixes', () {
    testWidgets(
      'tapping Annuler when stock is 0 closes without modifying cart',
      (tester) async {
        var adjusted = false;
        var authorized = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      DeficitArbitrationDialog.show(
                        context: context,
                        productName: 'Fer 12',
                        availableStock: 0,
                        requestedQuantity: 1,
                        onAuthorizeDeficit: (_, __) => authorized = true,
                        onAdjustQuantity: (_) => adjusted = true,
                      );
                    },
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        expect(find.text('Annuler'), findsOneWidget);
        await tester.tap(find.text('Annuler'));
        await tester.pumpAndSettle();

        expect(adjusted, isFalse);
        expect(authorized, isFalse);
        expect(find.byType(DeficitArbitrationDialog), findsNothing);
      },
    );

    testWidgets(
      'requires custom reason text when Autre motif commercial justifié is chosen',
      (tester) async {
        var authorized = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      DeficitArbitrationDialog.show(
                        context: context,
                        productName: 'Fer 12',
                        availableStock: 0,
                        requestedQuantity: 2,
                        onAuthorizeDeficit: (_, __) => authorized = true,
                        onAdjustQuantity: (_) {},
                      );
                    },
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        await tester.tap(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Autre motif commercial justifié').last);
        await tester.pumpAndSettle();

        await tester.tap(find.textContaining('Autoriser la vente avec déficit'));
        await tester.pumpAndSettle();

        expect(authorized, isFalse);
        expect(find.text('Veuillez préciser le motif.'), findsOneWidget);
      },
    );
  });

  group('StockTransfer dialog inline errors', () {
    testWidgets(
      'TransferMissingProductsDialog displays inline error instead of hidden SnackBar',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      TransferMissingProductsDialog.show(
                        context,
                        products: const [
                          TransferMissingDestinationProduct(
                            itemId: 1,
                            productName: 'Carreau 60x60',
                            suggestedPriceBuy: 5000,
                            suggestedPriceSell: null,
                          ),
                        ],
                      );
                    },
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Créer et réceptionner'));
        await tester.pumpAndSettle();

        expect(
          find.text('Indiquez un prix de vente valide pour « Carreau 60x60 ».'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'TransferResolveDiscrepancyDialog displays inline error for out-of-range quantity',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      TransferResolveDiscrepancyDialog.show(
                        context,
                        productName: 'Peinture 20L',
                        maxQuantity: 3,
                      );
                    },
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField).first, '9');
        await tester.tap(find.text('Enregistrer'));
        await tester.pumpAndSettle();

        expect(
          find.text('Indiquez une quantité entre 1 et 3.'),
          findsOneWidget,
        );
      },
    );
  });
}
