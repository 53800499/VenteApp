import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/sync/widgets/sync_status_indicator.dart';
import '../../features/auth/domain/entities/auth_entities.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';

import '../widgets/desktop_shell_scope.dart';
import '../widgets/header_lock_button.dart';

/// Composant d'actions d'en-tête unifié (Bouton Cadenas + Icône Cloud Sync).
/// Affiché dans les AppBars sur toutes les pages pour garantir la cohérence UX post-PIN,
/// et automatiquement masqué dans le shell Desktop Windows où [DesktopBreadcrumbHeader]
/// les affiche déjà en permanence.
class AppHeaderActions extends StatelessWidget {
  const AppHeaderActions({
    super.key,
    this.session,
    this.showLock = true,
    this.forceShow = false,
  });

  final AuthSession? session;
  final bool showLock;
  final bool forceShow;

  @override
  Widget build(BuildContext context) {
    if (!forceShow && DesktopShellScope.isActive(context)) {
      return const SizedBox.shrink();
    }

    AuthSession? activeSession = session;
    if (activeSession == null) {
      try {
        final authState = context.read<AuthBloc>().state;
        if (authState is AuthAuthenticated) {
          activeSession = authState.session;
        }
      } catch (_) {}
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showLock)
          const HeaderLockButton(),
        SyncStatusIndicator(session: activeSession),
      ],
    );
  }
}
