import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'dart:async';

import '../core/auth/app_lock_controller.dart';
import '../core/auth/cloud_session_coordinator.dart';
import '../core/auth/cloud_session_controller.dart';
import '../core/auth/cloud_session_repair_service.dart';
import '../core/network/api_client.dart';
import '../core/network/online_session_policy.dart';
import 'pages/app_bootstrap_page.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';
import '../core/theme/theme_mode_controller.dart';
import '../core/theme/ui_scale_controller.dart';
import '../features/auth/presentation/bloc/auth_bloc.dart';
import '../features/auth/presentation/pages/lock_screen_page.dart';
import 'di/injection_container.dart';


class ArikeApp extends StatefulWidget {
  const ArikeApp({super.key});

  @override
  State<ArikeApp> createState() => _ArikeAppState();
}

class _ArikeAppState extends State<ArikeApp> with WidgetsBindingObserver {

  late final AppSessionBloc _authBloc;
  late final CloudSessionController _cloudSession;
  StreamSubscription<AuthState>? _authSub;
  final _navigatorKey = GlobalKey<NavigatorState>();

  Route<void>? _lockOverlayRoute;
  bool _hasActiveAuthenticatedSession = false;

  void _dismissLockOverlay() {
    final route = _lockOverlayRoute;
    _lockOverlayRoute = null;
    if (route != null && route.isActive) {
      _navigatorKey.currentState?.removeRoute(route);
    }
  }

  @override

  void initState() {

    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _authBloc = sl<AppSessionBloc>();
    _hasActiveAuthenticatedSession = _authBloc.state is AuthAuthenticated;

    _cloudSession = sl<CloudSessionController>()..start();
    _authSub = _authBloc.stream.listen((state) {
      if (state is AuthAuthenticated) {
        _hasActiveAuthenticatedSession = true;
        unawaited(_cloudSession.refresh());
        _dismissLockOverlay();
      } else if (state is AuthLocked) {
        if (_hasActiveAuthenticatedSession &&
            !state.canGoBack &&
            _lockOverlayRoute == null) {
          final route = MaterialPageRoute<void>(
            settings: const RouteSettings(name: '/lock-overlay'),
            builder: (_) => const PopScope(
              canPop: false,
              child: LockScreenPage(),
            ),
          );
          _lockOverlayRoute = route;
          _navigatorKey.currentState?.push(route).then((_) {
            if (identical(_lockOverlayRoute, route)) {
              _lockOverlayRoute = null;
            }
          });
        }
      } else {
        _hasActiveAuthenticatedSession = false;
        _dismissLockOverlay();
      }
    });

    final sessionPolicy = sl<OnlineSessionPolicy>();
    final cloudCoordinator = sl<CloudSessionCoordinator>();
    final cloudRepair = sl<CloudSessionRepairService>();
    final apiClient = sl<ApiClient>();

    cloudCoordinator.bind(
      navigatorKey: _navigatorKey,
      onReconnectRequested: () {
        _authBloc.add(const AuthCloudReconnectRequested());
      },
    );

    sessionPolicy.onCloudSessionExpired = () {
      cloudCoordinator.handleInvalidRefreshToken(
        offerWhatsAppReconnect: true,
      );
    };

    apiClient.onRefreshTokenInvalid = () async {
      final outcome = await cloudRepair.onRefreshTokenRejected();
      if (outcome == CloudRepairOutcome.alreadyValid ||
          outcome == CloudRepairOutcome.refreshed ||
          outcome == CloudRepairOutcome.pinLogin) {
        cloudCoordinator.markCloudSessionValid();
        cloudRepair.clearAwaitingState();
      } else if (outcome == CloudRepairOutcome.failed) {
        // En cas d'échec du rafraîchissement cloud en arrière-plan, préserver la session
        // locale SQLite sans effacer les identifiants ni imposer d'écran PIN brutal.
        await cloudCoordinator.handleInvalidRefreshToken(
          offerWhatsAppReconnect: false,
          skipGrace: false,
        );
      }
    };

    apiClient.onRefreshTokenRestored = () async {
      cloudCoordinator.markCloudSessionValid();
      cloudRepair.clearAwaitingState();
      unawaited(_cloudSession.refresh());
    };

    _authBloc.add(const AuthBootstrapRequested());

    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(initDeferredServices());
    });

  }



  @override

  void dispose() {

    WidgetsBinding.instance.removeObserver(this);

    _authSub?.cancel();

    _authBloc.close();

    super.dispose();

  }



  @override

  void didChangeAppLifecycleState(AppLifecycleState state) {

    if (state == AppLifecycleState.paused) {
      sl<AppLockController>().markBackgrounded();
      return;
    }

    if (state == AppLifecycleState.resumed) {
      unawaited(_cloudSession.refresh());
      final lock = sl<AppLockController>();
      if (lock.isLockSuppressed) return;

      final authState = _authBloc.state;
      if (authState is AuthAuthenticated) {
        final autoLockMinutes = authState.session.autoLockMinutes;
        if (lock.requiresPinOnResume(autoLockMinutes)) {
          _authBloc.add(const AuthAppLockedRequested());
        }
      }
    }

  }



  @override
  Widget build(BuildContext context) {
    ensureUiScaleDependencies();
    ensureThemeModeDependencies();
    final uiScaleController = sl<UiScaleController>();
    final themeModeController = sl<ThemeModeController>();

    return BlocProvider.value(
      value: _authBloc,
      child: ListenableBuilder(
        listenable: Listenable.merge([uiScaleController, themeModeController]),
        builder: (context, _) {
          return Shortcuts(
            shortcuts: <ShortcutActivator, Intent>{
              // Zoom avant : Ctrl + Plus / Ctrl + Add (pavé numérique) / Ctrl + Equal
              const SingleActivator(LogicalKeyboardKey.equal, control: true):
                  const _ZoomInIntent(),
              const SingleActivator(LogicalKeyboardKey.add, control: true):
                  const _ZoomInIntent(),
              const SingleActivator(LogicalKeyboardKey.numpadAdd, control: true):
                  const _ZoomInIntent(),

              // Zoom arrière : Ctrl + Minus / Ctrl + NumpadSubtract
              const SingleActivator(LogicalKeyboardKey.minus, control: true):
                  const _ZoomOutIntent(),
              const SingleActivator(LogicalKeyboardKey.numpadSubtract, control: true):
                  const _ZoomOutIntent(),

              // Réinitialisation : Ctrl + 0 / Ctrl + Numpad 0
              const SingleActivator(LogicalKeyboardKey.digit0, control: true):
                  const _ResetZoomIntent(),
              const SingleActivator(LogicalKeyboardKey.numpad0, control: true):
                  const _ResetZoomIntent(),
            },
            child: Actions(
              actions: <Type, Action<Intent>>{
                _ZoomInIntent: CallbackAction<_ZoomInIntent>(
                  onInvoke: (_) {
                    uiScaleController.zoomIn();
                    return null;
                  },
                ),
                _ZoomOutIntent: CallbackAction<_ZoomOutIntent>(
                  onInvoke: (_) {
                    uiScaleController.zoomOut();
                    return null;
                  },
                ),
                _ResetZoomIntent: CallbackAction<_ResetZoomIntent>(
                  onInvoke: (_) {
                    uiScaleController.reset();
                    return null;
                  },
                ),
              },
              child: MaterialApp(
                navigatorKey: _navigatorKey,
                title: 'ARIKE',
                debugShowCheckedModeBanner: false,
                theme: AppTheme.light,
                darkTheme: AppTheme.dark,
                themeMode: themeModeController.themeMode,
                home: const AppBootstrapPage(),
                routes: AppRouter.routes(),
                onGenerateRoute: AppRouter.onGenerateRoute,
                builder: (context, child) {
                  final mediaQuery = MediaQuery.of(context);
                  return MediaQuery(
                    data: mediaQuery.copyWith(
                      textScaler: TextScaler.linear(uiScaleController.scaleFactor),
                    ),
                    child: child ?? const SizedBox.shrink(),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ZoomInIntent extends Intent {
  const _ZoomInIntent();
}

class _ZoomOutIntent extends Intent {
  const _ZoomOutIntent();
}

class _ResetZoomIntent extends Intent {
  const _ResetZoomIntent();
}
