import 'package:flutter/material.dart';

import '../../../../app/di/injection_container.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../app/theme/device_style_guide.dart';
import '../../../../core/errors/exception_mapper.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/sync/sync_conflict_service.dart';
import '../../../../core/sync/sync_service.dart';
import '../../../../shared/components/action_feedback.dart';
import '../../../../shared/components/app_page_container.dart';
import '../../../../shared/components/empty_list_placeholder.dart';
import '../../../../shared/components/skeleton_loaders.dart';
import '../../../../shared/components/app_header_actions.dart';
import '../../../../shared/enums/user_role.dart';
import '../../../auth/domain/entities/auth_entities.dart';
import '../../../help/presentation/widgets/module_help_button.dart';

/// ECR-20 — Résolution des conflits de synchronisation.
class SyncConflictsPage extends StatefulWidget {
  const SyncConflictsPage({super.key, required this.session});

  final AuthSession session;

  @override
  State<SyncConflictsPage> createState() => _SyncConflictsPageState();
}

class _SyncConflictsPageState extends State<SyncConflictsPage> {
  List<SyncConflictView> _conflicts = const [];
  bool _loading = true;
  String? _error;
  String? _resolvingKey;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await sl<SyncConflictService>().listConflicts(
        shopId: widget.session.shop.id,
      );
      if (!mounted) return;
      setState(() {
        _conflicts = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = friendlyErrorMessage(e);
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.session.user.role != UserRole.owner) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Conflits de synchronisation'),
          actions: const [
            ModuleHelpButton(articleId: 'sync_offline'),
            AppHeaderActions(),
          ],
        ),
        body: AppPageContainer.readable(
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(context.deviceStyle.horizontalPadding),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.admin_panel_settings_outlined,
                        size: 40,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Résolution réservée au propriétaire',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      const Text(
                        'Seul le propriétaire peut arbitrer les conflits entre '
                        'cet appareil et le serveur. Contactez le gérant pour '
                        'ouvrir Paramètres > Conflits de synchronisation et '
                        'débloquer la synchronisation.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Conflits de synchronisation'),
        actions: const [
          ModuleHelpButton(articleId: 'sync_offline'),
          AppHeaderActions(),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const SaleListSkeleton();
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!),
            const SizedBox(height: AppSpacing.md),
            FilledButton(onPressed: _load, child: const Text('Réessayer')),
          ],
        ),
      );
    }

    if (_conflicts.isEmpty) {
      return EmptyListPlaceholder.refreshable(
        icon: Icons.sync_problem_outlined,
        title: 'Aucun conflit en attente',
        onRefresh: _load,
      );
    }

    return AppPageContainer.readable(
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.all(context.deviceStyle.horizontalPadding),
          children: [
            Card(
              color: Theme.of(context).colorScheme.primaryContainer.withValues(
                    alpha: 0.35,
                  ),
              child: const Padding(
                padding: EdgeInsets.all(AppSpacing.md),
                child: Text(
                  'Les ventes et dettes sont fusionnées automatiquement '
                  'lorsque possible. Comparez la version sur cet appareil '
                  'avec celle du serveur pour arbitrer les conflits ci-dessous.',
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            ..._conflicts.map(_buildConflictCard),
          ],
        ),
      ),
    );
  }

  Widget _buildConflictCard(SyncConflictView conflict) {
    final resolving = _resolvingKey == conflict.key;

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${_entityLabel(conflict.entityTable)} #${conflict.recordId}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (conflict.operation != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text('Opération : ${conflict.operation}'),
            ],
            if (conflict.localDetails != null ||
                conflict.serverMessage != null ||
                conflict.serverDetails != null) ...[
              const SizedBox(height: AppSpacing.sm),
              LayoutBuilder(
                builder: (context, constraints) {
                  final sideBySide = constraints.maxWidth >= 620 &&
                      conflict.localDetails != null &&
                      (conflict.serverDetails != null ||
                          conflict.serverMessage != null);

                  final localPanel = conflict.localDetails == null
                      ? null
                      : _ConflictVersionBox(
                          title: 'Version sur cet appareil',
                          icon: Icons.devices_outlined,
                          accent: Theme.of(context).colorScheme.primary,
                          backgroundColor: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest,
                          details: conflict.localDetails!,
                        );

                  final serverPanel = (conflict.serverMessage == null &&
                          conflict.serverDetails == null)
                      ? null
                      : _ConflictVersionBox(
                          title: 'Version serveur',
                          icon: Icons.cloud_outlined,
                          accent: Theme.of(context).colorScheme.error,
                          backgroundColor: Theme.of(context)
                              .colorScheme
                              .errorContainer
                              .withValues(alpha: 0.25),
                          message: conflict.serverMessage,
                          details: conflict.serverDetails,
                        );

                  if (sideBySide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: localPanel!),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(child: serverPanel!),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ?localPanel,
                      if (localPanel != null && serverPanel != null)
                        const SizedBox(height: AppSpacing.sm),
                      ?serverPanel,
                    ],
                  );
                },
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            if (resolving)
              const Center(child: CircularProgressIndicator())
            else
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  FilledButton(
                    onPressed: () => _resolve(conflict, keepLocal: true),
                    child: const Text('Garder la mienne'),
                  ),
                  OutlinedButton(
                    onPressed: () => _resolve(conflict, keepLocal: false),
                    child: const Text('Garder serveur'),
                  ),
                  if (conflict.canMerge)
                    TextButton(
                      onPressed: () => _merge(conflict),
                      child: const Text('Fusionner'),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  String _entityLabel(String table) {
    return switch (table) {
      'customers' => 'Client',
      'products' => 'Produit',
      'categories' => 'Catégorie',
      'sales' => 'Vente',
      'debts' => 'Dette',
      'sales_orders' => 'Commande client',
      _ => table,
    };
  }

  Future<void> _resolve(SyncConflictView conflict, {required bool keepLocal}) async {
    final label = keepLocal ? 'garder votre version' : 'accepter la version serveur';
    final deliverNote = !keepLocal && conflict.isSalesOrderDeliverConflict
        ? '\n\nAttention : la vente et le stock déjà enregistrés localement '
            'ne seront pas annulés automatiquement.'
        : '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmer'),
        content: Text('Voulez-vous $label pour cet élément ?$deliverNote'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _resolvingKey = conflict.key);
    try {
      final service = sl<SyncConflictService>();
      if (keepLocal) {
        await service.keepLocal(
          shopId: widget.session.shop.id,
          userId: widget.session.user.id,
          conflict: conflict,
        );
      } else {
        await service.keepServer(
          shopId: widget.session.shop.id,
          userId: widget.session.user.id,
          conflict: conflict,
        );
      }
      if (keepLocal) {
        sl<SyncService>().scheduleSync(shopId: widget.session.shop.id);
      }
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      await ActionFeedback.showSuccess(
        context: context,
        title: keepLocal ? 'Version locale conservée' : 'Version serveur acceptée',
        message: keepLocal
            ? 'La resynchronisation a été lancée.'
            : 'Le conflit a été résolu.',
      );
    } on Failure catch (e) {
      if (!mounted) return;
      await ActionFeedback.showErrorDialog(
        context,
        title: 'Résolution impossible',
        message: friendlyErrorMessage(e),
      );
    } catch (e) {
      if (!mounted) return;
      await ActionFeedback.showErrorDialog(
        context,
        title: 'Résolution impossible',
        message: friendlyErrorMessage(e),
      );
    } finally {
      if (mounted) setState(() => _resolvingKey = null);
    }
  }

  Future<void> _merge(SyncConflictView conflict) async {
    final confirmed = await ActionFeedback.confirm(
      context: context,
      title: 'Fusionner',
      message: conflict.isAutoMerged
          ? 'Accepter la fusion automatique pour cet élément ?'
          : 'Tenter une fusion puis resynchroniser ?',
      confirmLabel: 'Fusionner',
    );
    if (confirmed != true || !mounted) return;

    setState(() => _resolvingKey = conflict.key);
    try {
      await sl<SyncConflictService>().merge(
        shopId: widget.session.shop.id,
        userId: widget.session.user.id,
        conflict: conflict,
      );
      if (conflict.queueId != null) {
        sl<SyncService>().scheduleSync(shopId: widget.session.shop.id);
      }
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      await ActionFeedback.showSuccess(
        context: context,
        title: 'Fusion effectuée',
        message: 'Le conflit a été traité.',
      );
    } on Failure catch (e) {
      if (!mounted) return;
      await ActionFeedback.showErrorDialog(
        context,
        title: 'Fusion impossible',
        message: friendlyErrorMessage(e),
      );
    } catch (e) {
      if (!mounted) return;
      await ActionFeedback.showErrorDialog(
        context,
        title: 'Fusion impossible',
        message: friendlyErrorMessage(e),
      );
    } finally {
      if (mounted) setState(() => _resolvingKey = null);
    }
  }
}

class _ConflictVersionBox extends StatelessWidget {
  const _ConflictVersionBox({
    required this.title,
    required this.icon,
    required this.accent,
    required this.backgroundColor,
    this.message,
    this.details,
  });

  final String title;
  final IconData icon;
  final Color accent;
  final Color backgroundColor;
  final String? message;
  final String? details;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: accent),
              const SizedBox(width: AppSpacing.xs),
              Text(
                title,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
          if (message != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(message!, style: Theme.of(context).textTheme.bodySmall),
          ],
          if (details != null) ...[
            const SizedBox(height: AppSpacing.xs),
            SelectableText(
              details!,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}
