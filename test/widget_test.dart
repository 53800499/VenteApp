import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ARIKE/app/app.dart';
import 'package:ARIKE/app/di/injection_container.dart';
import 'package:ARIKE/core/auth/cloud_session_controller.dart';
import 'package:ARIKE/core/sync/sync_service.dart';
import 'package:ARIKE/features/onboarding/presentation/pages/splash_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('ARIKE démarre avec le splash', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await initDependencies();
    await initDeferredServices();
    await tester.pumpWidget(const ArikeApp());
    await tester.pump();

    expect(find.byType(ArikeApp), findsOneWidget);
    expect(find.byType(SplashPage), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    // Dispose the widget tree to cancel repeating background animations
    await tester.pumpWidget(const SizedBox());

    // Dispose the cloud session controller & sync service timers
    if (sl.isRegistered<CloudSessionController>()) {
      sl<CloudSessionController>().dispose();
    }
    if (sl.isRegistered<SyncService>()) {
      sl<SyncService>().dispose();
    }
  });
}
