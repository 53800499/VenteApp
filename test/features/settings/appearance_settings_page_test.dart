import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ARIKE/app/di/injection_container.dart';
import 'package:ARIKE/app/theme/app_theme.dart';
import 'package:ARIKE/core/theme/ui_scale_controller.dart';
import 'package:ARIKE/features/auth/domain/entities/auth_entities.dart';
import 'package:ARIKE/features/settings/presentation/pages/categories/appearance_settings_page.dart';
import 'package:ARIKE/shared/enums/user_role.dart';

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

  testWidgets('AppearanceSettingsPage displays text scaling section and allows changing font size', (tester) async {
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
        home: const AppearanceSettingsPage(session: session),
      ),
    );

    await tester.pumpAndSettle();

    // Verify section header is visible
    expect(
      find.text('Taille de police globale (Application & Barre latérale)'),
      findsOneWidget,
    );
    expect(find.text('100%'), findsWidgets);
    expect(find.text('Grand (115%) — Recommandé'), findsOneWidget);

    // Scroll into view & tap on Grand (115%)
    final largeChoice = find.text('Grand (115%) — Recommandé');
    await tester.ensureVisible(largeChoice);
    await tester.pumpAndSettle();
    await tester.tap(largeChoice);
    await tester.pumpAndSettle();

    final scaleController = sl<UiScaleController>();
    expect(scaleController.scaleFactor, 1.15);
    expect(scaleController.percentage, 115);
    expect(find.text('115%'), findsWidgets);
  });
}

