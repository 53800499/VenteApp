import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';

import '../../../app/di/injection_container.dart';
import '../../../app/theme/app_tokens.dart';
import '../../auth/cloud_link_status.dart';
import '../../auth/cloud_session_controller.dart';
import '../../auth/cloud_session_status.dart';
import '../../auth/cloud_session_repair_service.dart';
import '../../auth/recent_pin_proof.dart';
import '../../sync/sync_display_message.dart';
import '../../sync/sync_service.dart';
import '../../sync/sync_snapshot.dart';
import '../../sync/widgets/sync_status_indicator.dart';
import '../../../shared/widgets/desktop_shell_scope.dart';
import '../network_info.dart';
import '../network_monitor.dart';

/// Bandeau d'état cloud (connexion + synchronisation), indépendant de l'auth locale.
class OfflineModeBanner extends StatefulWidget {
  const OfflineModeBanner({
    super.key,
    this.onlinePreferredMessage,
    this.showWhenSynced = false,
    this.forceShow = false,
  });

  /// Message alternatif sur les écrans admin (Paramètres, Équipe…).
  final String? onlinePreferredMessage;

  /// Afficher aussi l'état « synchronisé » (🟢) sur l'accueil.
  final bool showWhenSynced;

  /// Affiche même à l'intérieur du shell Desktop.
  final bool forceShow;

  /// Cache local affiché ; écritures réservées au serveur.
  static const adminCacheMessage =
      'Hors ligne — affichage des données de cet appareil. '
      'La connexion cloud est nécessaire pour faire des modifications.';

  /// Statistiques / rapports basés sur les données locales.
  static const hybridReadMessage =
      'Hors ligne — statistiques basées sur les données de cet appareil.';

  @override
  State<OfflineModeBanner> createState() => _OfflineModeBannerState();
}

class _OfflineModeBannerState extends State<OfflineModeBanner> {
  /// Durée d'affichage du bandeau « Synchronisé » avant disparition auto.
  /// Les autres états (hors ligne, en cours, erreur) restent affichés.
  static const _syncedAutoHideDelay = Duration(minutes: 3);

  bool? _offline;

  /// Vrai lorsque le bandeau « Synchronisé » a été masqué après son délai.
  bool _syncedDismissed = false;
  Timer? _syncedHideTimer;

  /// Message actuellement fermé manuellement par l'utilisateur via l'icône de fermeture.
  String? _dismissedMessage;

  @override
  void initState() {
    super.initState();
    sl<NetworkInfo>().isConnected.then((connected) {
      if (mounted) setState(() => _offline = !connected);
    });
  }

  @override
  void dispose() {
    _syncedHideTimer?.cancel();
    super.dispose();
  }

  /// Gère la disparition automatique du seul état « synchronisé ».
  ///
  /// - État synchronisé : programme un masquage après [_syncedAutoHideDelay].
  /// - Tout autre état : réarme (le bandeau réapparaîtra brièvement au prochain
  ///   retour à l'état synchronisé) et n'est jamais masqué automatiquement.
  void _handleSyncedVisibility(CloudLinkStatus status) {
    final isSynced = status == CloudLinkStatus.connected;
    if (isSynced) {
      // Réarme le masquage manuel pour qu'une future coupure réseau réapparaisse.
      _dismissedMessage = null;
    }
    if (isSynced && widget.showWhenSynced) {
      if (!_syncedDismissed && _syncedHideTimer == null) {
        _syncedHideTimer = Timer(_syncedAutoHideDelay, () {
          _syncedHideTimer = null;
          if (mounted) setState(() => _syncedDismissed = true);
        });
      }
    } else {
      _syncedHideTimer?.cancel();
      _syncedHideTimer = null;
      // Réarme pour que le prochain « Synchronisé » soit de nouveau affiché.
      _syncedDismissed = false;
    }
  }

  String _messageForStatus(CloudLinkStatus status, {SyncSnapshot? sync, NetworkMonitor? monitor}) {
    if (widget.onlinePreferredMessage != null &&
        status == CloudLinkStatus.disconnected) {
      return widget.onlinePreferredMessage!;
    }

    if (sync != null && sync.pendingQueueCount > 0 && status == CloudLinkStatus.syncing) {
      return '${sync.pendingQueueCount} modification(s) en attente d\'envoi au cloud...';
    }

    if (status == CloudLinkStatus.disconnected &&
        (monitor?.isLocalOnly == true ||
            sync?.indicatorState == SyncIndicatorState.waitingForConnection)) {
      if (sync != null && sync.pendingQueueCount > 0) {
        return 'Serveur ARIKE non joignable — ${sync.pendingQueueCount} modification(s) en attente.';
      }
      return 'Réseau présent, mais serveur ARIKE non joignable.';
    }

    if (status == CloudLinkStatus.disconnected && sync != null && sync.pendingQueueCount > 0) {
      return 'Hors ligne — ${sync.pendingQueueCount} modification(s) en attente d\'envoi dès la reconnexion.';
    }

    return switch (status) {
      CloudLinkStatus.connected =>
        'Données synchronisées avec le cloud.',
      CloudLinkStatus.disconnected =>
        'Hors ligne — vous pouvez continuer à vendre sans connexion.',
      CloudLinkStatus.syncing =>
        'Synchronisation en cours...',
      CloudLinkStatus.syncError =>
        'Erreur de synchronisation. Vérifiez votre connexion.',
      CloudLinkStatus.localOnly =>
        'Mode local activé — données stockées uniquement sur cet appareil.',
    };
  }

  Color _backgroundForStatus(BuildContext context, CloudLinkStatus status) {
    final scheme = Theme.of(context).colorScheme;
    return switch (status) {
      CloudLinkStatus.connected => scheme.primaryContainer,
      CloudLinkStatus.disconnected => scheme.tertiaryContainer,
      CloudLinkStatus.syncing => scheme.secondaryContainer,
      CloudLinkStatus.syncError => scheme.errorContainer,
      CloudLinkStatus.localOnly => scheme.surfaceContainerHighest,
    };
  }

  Color _foregroundForStatus(BuildContext context, CloudLinkStatus status) {
    final scheme = Theme.of(context).colorScheme;
    return switch (status) {
      CloudLinkStatus.connected => scheme.onPrimaryContainer,
      CloudLinkStatus.disconnected => scheme.onTertiaryContainer,
      CloudLinkStatus.syncing => scheme.onSecondaryContainer,
      CloudLinkStatus.syncError => scheme.onErrorContainer,
      CloudLinkStatus.localOnly => scheme.onSurfaceVariant,
    };
  }

  IconData _iconForStatus(CloudLinkStatus status) => switch (status) {
        CloudLinkStatus.connected => Icons.cloud_done_outlined,
        CloudLinkStatus.disconnected => Icons.cloud_off_outlined,
        CloudLinkStatus.syncing => Icons.cloud_sync_outlined,
        CloudLinkStatus.syncError => Icons.warning_amber_outlined,
        CloudLinkStatus.localOnly => Icons.storage_outlined,
      };

  @override
  Widget build(BuildContext context) {
    if (!widget.forceShow && DesktopShellScope.isActive(context)) {
      return const SizedBox.shrink();
    }

    final networkMonitor = sl.isRegistered<NetworkMonitor>()
        ? sl<NetworkMonitor>()
        : null;

    return ValueListenableBuilder<CloudSessionStatus>(
      valueListenable: sl<CloudSessionController>().notifier,
      builder: (context, session, _) {
        return StreamBuilder<List<ConnectivityResult>>(
          stream: Connectivity().onConnectivityChanged,
          builder: (context, connectivitySnapshot) {
            Widget buildContent(BuildContext context) {
              final bool isOffline;
              if (networkMonitor != null) {
                isOffline = !networkMonitor.isOnline;
              } else if (connectivitySnapshot.hasData) {
                isOffline = connectivitySnapshot.data!
                    .every((r) => r == ConnectivityResult.none);
              } else {
                isOffline = _offline ?? false;
              }

              return StreamBuilder<SyncSnapshot>(
                initialData: sl<SyncService>().currentSnapshot,
                stream: sl<SyncService>().snapshots,
                builder: (context, syncSnapshot) {
                  return ValueListenableBuilder<bool>(
                    valueListenable: sl<CloudSessionRepairService>()
                        .awaitingPinUnlockNotifier,
                    builder: (context, isAwaitingPin, child) {
                      return ValueListenableBuilder<bool>(
                        valueListenable: sl<CloudSessionRepairService>()
                            .repairInProgressNotifier,
                        builder: (context, isRepairing, _) {
                          final sync = syncSnapshot.data ?? const SyncSnapshot.idle();

                          if (isRepairing && sync.blockReason == null && !isOffline) {
                            return _sessionBanner(
                              context,
                              message: 'Reconnexion cloud en cours…',
                              background: Theme.of(context).colorScheme.secondaryContainer,
                              foreground: Theme.of(context).colorScheme.onSecondaryContainer,
                              icon: Icons.cloud_sync_outlined,
                              emoji: '🔄',
                              onTap: () => SyncStatusIndicator.showDetailsSheet(
                                context,
                                snapshot: sync,
                              ),
                            );
                          }

                          final status = resolveCloudLinkStatus(
                            isConnected: !isOffline,
                            sync: sync,
                          );

                          // Si la synchronisation marche très bien (pas de blocage) OU si une preuve PIN est en mémoire,
                          // effacer tout état d'attente résiduel et ne JAMAIS afficher de bannière PIN ni bloquer.
                          final hasRecentPin = sl.isRegistered<RecentPinProof>() &&
                              sl<RecentPinProof>().hasRecentProof;
                          if ((sync.blockReason == null || hasRecentPin) && isAwaitingPin) {
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              sl<CloudSessionRepairService>().clearAwaitingState();
                            });
                          }

                          // Afficher le message d'attente de reconnexion UNIQUEMENT si la synchro est réellement bloquée par la session
                          final isAuthBlocked = sync.blockReason != null &&
                              (sync.blockReason!.toLowerCase().contains('session') ||
                               sync.blockReason!.toLowerCase().contains('authentification') ||
                               sync.blockReason!.toLowerCase().contains('reconnecter') ||
                               sync.blockReason!.toLowerCase().contains('pin'));

                          if (isAwaitingPin && isAuthBlocked && !isOffline && !hasRecentPin) {
                            return _sessionBanner(
                              context,
                              message: CloudSessionRepairService.awaitingPinUnlockMessage,
                              background: Theme.of(context).colorScheme.tertiaryContainer,
                              foreground: Theme.of(context).colorScheme.onTertiaryContainer,
                              icon: Icons.cloud_off_outlined,
                              emoji: '🟠',
                              onTap: () => SyncStatusIndicator.showDetailsSheet(
                                context,
                                snapshot: sync,
                              ),
                            );
                          }

                          // Niveaux dégradés de session cloud : priment sur l'indicateur de
                          // synchro, restent visibles (pas de disparition auto).
                          if (session.level == CloudSessionLevel.actionRequired) {
                            return _sessionBanner(
                              context,
                              message: session.userMessage,
                              background: Theme.of(context).colorScheme.errorContainer,
                              foreground: Theme.of(context).colorScheme.onErrorContainer,
                              icon: Icons.gpp_maybe_outlined,
                              emoji: '⛔',
                              onTap: () => SyncStatusIndicator.showDetailsSheet(
                                context,
                                snapshot: sync,
                              ),
                            );
                          }
                          if (session.level == CloudSessionLevel.offlineProlonged) {
                            return _sessionBanner(
                              context,
                              message: session.userMessage,
                              background: Theme.of(context).colorScheme.tertiaryContainer,
                              foreground: Theme.of(context).colorScheme.onTertiaryContainer,
                              icon: Icons.cloud_off_outlined,
                              emoji: '🟠',
                              onTap: () => SyncStatusIndicator.showDetailsSheet(
                                context,
                                snapshot: sync,
                              ),
                            );
                          }

                          _handleSyncedVisibility(status);

                          // Masquer en mode local si showWhenSynced est false
                          if (status == CloudLinkStatus.localOnly &&
                              !widget.showWhenSynced) {
                            return const SizedBox.shrink();
                          }

                          if (status == CloudLinkStatus.connected &&
                              (!widget.showWhenSynced || _syncedDismissed)) {
                            return const SizedBox.shrink();
                          }

                          final message = SyncDisplayMessage.dedupe(sync.blockReason) ??
                              _messageForStatus(status, sync: sync, monitor: networkMonitor);
                          final foreground = _foregroundForStatus(context, status);

                        final bool canShowDetails = sync.cloudSyncEnabled &&
                            (sync.blockReason != null ||
                                sync.pendingQueueCount > 0 ||
                                status != CloudLinkStatus.connected);

                        return _sessionBanner(
                          context,
                          message: message,
                          background: _backgroundForStatus(context, status),
                          foreground: foreground,
                          icon: _iconForStatus(status),
                          emoji: status.emoji,
                          onTap: canShowDetails
                              ? () => SyncStatusIndicator.showDetailsSheet(
                                    context,
                                    snapshot: sync,
                                  )
                              : null,
                        );
                      },
                    );
                  },
                );
              },
            );
          }

            if (networkMonitor != null) {
              return ValueListenableBuilder<NetworkState>(
                valueListenable: networkMonitor.stateNotifier,
                builder: (context, _, child) => buildContent(context),
              );
            }
            return buildContent(context);
          },
        );
      },
    );
  }

  Widget _sessionBanner(
    BuildContext context, {
    required String message,
    required Color background,
    required Color foreground,
    required IconData icon,
    required String emoji,
    VoidCallback? onTap,
    List<Widget>? actions,
  }) {
    if (_dismissedMessage == message) {
      return const SizedBox.shrink();
    }

    final content = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1.0),
                child: Icon(icon, size: 18, color: foreground),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  '$emoji $message',
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: foreground,
                      ),
                ),
              ),
              IconButton(
                icon: Icon(Icons.close, size: 18, color: foreground),
                tooltip: 'Fermer la bannière',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: () {
                  setState(() {
                    _dismissedMessage = message;
                  });
                },
              ),
            ],
          ),
          if (actions != null && actions.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: AppSpacing.xs,
              children: actions,
            ),
          ],
        ],
      ),
    );

    return Material(
      color: background,
      child: onTap != null
          ? InkWell(
              onTap: onTap,
              child: content,
            )
          : content,
    );
  }
}
