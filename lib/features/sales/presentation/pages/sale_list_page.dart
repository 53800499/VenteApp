import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../dashboard/presentation/bloc/dashboard_bloc.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/responsive/breakpoints.dart';
import '../../../../core/responsive/responsive_builder.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../auth/domain/entities/auth_entities.dart';
import '../../../../shared/components/empty_list_placeholder.dart';
import '../../../../shared/components/skeleton_loaders.dart';
import '../../../../shared/enums/permission.dart';
import '../../../../shared/guards/permission_guard.dart';
import '../../domain/entities/sale_entities.dart';
import '../bloc/sale_list_bloc.dart';
import 'new_sale_page.dart';
import 'sale_detail_page.dart';
import 'quick_sale_page.dart';
import '../../../voice_input/presentation/widgets/voice_assistant_fab.dart';
import '../../../../shared/guards/module_activity_guard.dart';
import '../widgets/desktop_sale_list_view.dart';

class SaleListPage extends StatefulWidget {
  const SaleListPage({super.key, required this.session});

  final AuthSession session;

  @override
  State<SaleListPage> createState() => _SaleListPageState();
}

class _SaleListPageState extends State<SaleListPage> {
  final _searchController = TextEditingController();
  SaleStatus? _statusFilter;
  bool _cashQueueOnly = false;

  bool get _canCreate => PermissionGuard.can(
        widget.session.user.permissions,
        Permission.salesCreate,
      );

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ModuleActivityGuard(
      moduleKey: 'SALES',
      session: widget.session,
      moduleName: 'Ventes & Caisse',
      moduleIcon: Icons.point_of_sale_outlined,
      child: ResponsiveBuilder(
        builder: (context, screenType) {
          final isDesktop = Breakpoints.useDataTable(MediaQuery.sizeOf(context).width);

          if (isDesktop) {
            return BlocBuilder<SaleListBloc, SaleListState>(
              builder: (context, state) {
                if (state.status == SaleListStatus.initial ||
                    (state.status == SaleListStatus.loading && state.sales.isEmpty)) {
                  return const Scaffold(body: SaleListSkeleton());
                }
                return Scaffold(
                  body: DesktopSaleListView(
                    session: widget.session,
                    state: state,
                    searchController: _searchController,
                    onSearchChanged: (value) {
                      setState(() {});
                      context.read<SaleListBloc>().add(SaleListSearchChanged(value));
                    },
                    onClearSearch: () {
                      _searchController.clear();
                      context.read<SaleListBloc>().add(const SaleListSearchChanged(''));
                      setState(() {});
                    },
                    onRefresh: () async {
                      context.read<SaleListBloc>().add(const SaleListRefreshRequested());
                      await context.read<SaleListBloc>().stream.firstWhere(
                            (s) => s.status == SaleListStatus.loaded && !s.isRefreshing,
                          );
                    },
                    onNewSale: () => _openNewSale(context),
                    onQuickSale: () => _openQuickSale(context),
                    onSaleTap: (id) => _openDetail(context, id),
                    canCreate: _canCreate,
                  ),
                );
              },
            );
          }

          // --- RENDU MOBILE STRICTEMENT IDENTIQUE ET PRÉSERVÉ ---
          return Scaffold(
            body: Column(
              children: [
                BlocBuilder<SaleListBloc, SaleListState>(
                  buildWhen: (prev, curr) =>
                      prev.isRefreshing != curr.isRefreshing,
                  builder: (context, state) {
                    if (!state.isRefreshing) {
                      return const SizedBox.shrink();
                    }
                    return const LinearProgressIndicator();
                  },
                ),
                ResponsiveBuilder(
                  builder: (context, screenType) {
                    final horizontal = Breakpoints.horizontalPaddingForWidth(
                      MediaQuery.sizeOf(context).width,
                    );
                    return Padding(
                      padding: EdgeInsets.fromLTRB(
                        horizontal,
                        AppSpacing.sm,
                        horizontal,
                        AppSpacing.sm,
                      ),
                      child: TextField(
                        controller: _searchController,
                        decoration: InputDecoration(
                          hintText: 'Rechercher par n° de reçu…',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear),
                                  onPressed: () {
                                    _searchController.clear();
                                    context.read<SaleListBloc>().add(
                                          const SaleListSearchChanged(''),
                                        );
                                    setState(() {});
                                  },
                                )
                              : null,
                        ),
                        onChanged: (value) {
                          setState(() {});
                          context
                              .read<SaleListBloc>()
                              .add(SaleListSearchChanged(value));
                        },
                      ),
                    );
                  },
                ),
                SizedBox(
                  height: 40,
                  child: BlocBuilder<SaleListBloc, SaleListState>(
                    builder: (context, chipState) {
                      final cashQueueCount = chipState.sales
                          .where((s) =>
                              s.status == SaleStatus.pending ||
                              s.status == SaleStatus.processing)
                          .length;
                      return ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                        children: [
                          FilterChip(
                            label: const Text('Toutes'),
                            selected: _statusFilter == null && !_cashQueueOnly,
                            onSelected: (_) => setState(() {
                              _statusFilter = null;
                              _cashQueueOnly = false;
                            }),
                            visualDensity: VisualDensity.compact,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          FilterChip(
                            label: Text('File Caisse ($cashQueueCount)'),
                            selected: _cashQueueOnly,
                            onSelected: (s) => setState(() {
                              _cashQueueOnly = s;
                              if (s) _statusFilter = null;
                            }),
                            visualDensity: VisualDensity.compact,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          FilterChip(
                            label: const Text('En attente'),
                            selected: !_cashQueueOnly && _statusFilter == SaleStatus.pending,
                            onSelected: (s) => setState(() {
                              _cashQueueOnly = false;
                              _statusFilter = s ? SaleStatus.pending : null;
                            }),
                            visualDensity: VisualDensity.compact,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          FilterChip(
                            label: const Text('En caisse'),
                            selected: !_cashQueueOnly && _statusFilter == SaleStatus.processing,
                            onSelected: (s) => setState(() {
                              _cashQueueOnly = false;
                              _statusFilter = s ? SaleStatus.processing : null;
                            }),
                            visualDensity: VisualDensity.compact,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          FilterChip(
                            label: const Text('Brouillons'),
                            selected: !_cashQueueOnly && _statusFilter == SaleStatus.draft,
                            onSelected: (s) => setState(() {
                              _cashQueueOnly = false;
                              _statusFilter = s ? SaleStatus.draft : null;
                            }),
                            visualDensity: VisualDensity.compact,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          FilterChip(
                            label: const Text('Retournées'),
                            selected: !_cashQueueOnly && _statusFilter == SaleStatus.returned,
                            onSelected: (s) => setState(() {
                              _cashQueueOnly = false;
                              _statusFilter = s ? SaleStatus.returned : null;
                            }),
                            visualDensity: VisualDensity.compact,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          FilterChip(
                            label: const Text('Finalisées'),
                            selected: !_cashQueueOnly && _statusFilter == SaleStatus.completed,
                            onSelected: (s) => setState(() {
                              _cashQueueOnly = false;
                              _statusFilter = s ? SaleStatus.completed : null;
                            }),
                            visualDensity: VisualDensity.compact,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          FilterChip(
                            label: const Text('Annulées'),
                            selected: !_cashQueueOnly && _statusFilter == SaleStatus.cancelled,
                            onSelected: (s) => setState(() {
                              _cashQueueOnly = false;
                              _statusFilter = s ? SaleStatus.cancelled : null;
                            }),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Expanded(
                  child: BlocBuilder<SaleListBloc, SaleListState>(
                    builder: (context, state) {
                      return switch (state.status) {
                        SaleListStatus.initial ||
                        SaleListStatus.loading when state.sales.isEmpty =>
                          const SaleListSkeleton(),
                        SaleListStatus.failure when state.sales.isEmpty =>
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    state.errorMessage ??
                                        'Erreur de chargement',
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                  FilledButton(
                                    onPressed: () => context
                                        .read<SaleListBloc>()
                                        .add(const SaleListLoadRequested()),
                                    child: const Text('Réessayer'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        SaleListStatus.loaded ||
                        SaleListStatus.loading ||
                        SaleListStatus.failure =>
                          RefreshIndicator(
                            onRefresh: () async {
                              context
                                  .read<SaleListBloc>()
                                  .add(const SaleListRefreshRequested());
                              await context
                                  .read<SaleListBloc>()
                                  .stream
                                  .firstWhere(
                                    (s) =>
                                        s.status == SaleListStatus.loaded &&
                                        !s.isRefreshing,
                                  );
                            },
                            child: Builder(
                              builder: (context) {
                                final sortedSales = state.sales
                                    .where((s) {
                                      if (_cashQueueOnly) {
                                        return s.status == SaleStatus.pending ||
                                            s.status == SaleStatus.processing;
                                      }
                                      return _statusFilter == null ||
                                          s.status == _statusFilter;
                                    })
                                    .toList()
                                  ..sort((a, b) {
                                    final cmp =
                                        b.createdAt.compareTo(a.createdAt);
                                    if (cmp != 0) return cmp;
                                    return b.id.compareTo(a.id);
                                  });

                                if (sortedSales.isEmpty) {
                                  return const EmptyListPlaceholder(
                                    embedded: true,
                                    icon: Icons.receipt_long_outlined,
                                    title: 'Aucune vente enregistrée',
                                  );
                                }

                                return ListView.separated(
                                  padding: EdgeInsets.fromLTRB(
                                    AppSpacing.md,
                                    AppSpacing.sm,
                                    AppSpacing.md,
                                    context.isCompactScreen
                                        ? 110.0
                                        : AppSpacing.md,
                                  ),
                                  itemCount: sortedSales.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: AppSpacing.sm),
                                  itemBuilder: (context, index) {
                                    final sale = sortedSales[index];
                                    return _SaleListTile(
                                      sale: sale,
                                      onTap: () => _openDetail(
                                        context,
                                        sale.id,
                                      ),
                                    );
                                  },
                                );
                              },
                            ),
                          ),
                        SaleListStatus.initial =>
                          const Center(child: CircularProgressIndicator()),
                      };
                    },
                  ),
                ),
              ],
            ),
            floatingActionButton: VoiceAwareFabColumn(
              session: widget.session,
              heroTag: 'voice_fab_sales',
              actionButtons: _canCreate
                  ? [
                      FloatingActionButton.extended(
                        heroTag: 'quick_sale',
                        onPressed: () => _openQuickSale(context),
                        backgroundColor: const Color(0xFFF59E0B),
                        foregroundColor: Colors.white,
                        icon: const Icon(Icons.flash_on_rounded),
                        label: const Text(
                          'Rapide',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      FloatingActionButton.extended(
                        heroTag: 'new_sale',
                        onPressed: () => _openNewSale(context),
                        backgroundColor: const Color(0xFF10B981),
                        foregroundColor: Colors.white,
                        icon: const Icon(Icons.add_shopping_cart_rounded),
                        label: const Text(
                          'Nouvelle vente',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ]
                  : const [],
            ),
          );
        },
      ),
    );
  }

  Future<void> _openNewSale(BuildContext context) async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => NewSalePage(session: widget.session),
      ),
    );
    if (created == true && context.mounted) {
      context.read<SaleListBloc>().add(const SaleListLocalRefreshRequested());
      context.read<DashboardBloc>().add(const DashboardRefreshRequested());
    }
  }

  Future<void> _openQuickSale(BuildContext context) async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => QuickSalePage(session: widget.session),
      ),
    );
    if (created == true && context.mounted) {
      context.read<SaleListBloc>().add(const SaleListLocalRefreshRequested());
      context.read<DashboardBloc>().add(const DashboardRefreshRequested());
    }
  }

  Future<void> _openDetail(BuildContext context, int saleId) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SaleDetailPage(
          session: widget.session,
          saleId: saleId,
        ),
      ),
    );
    if (context.mounted) {
      context.read<SaleListBloc>().add(const SaleListLocalRefreshRequested());
      context.read<DashboardBloc>().add(const DashboardRefreshRequested());
    }
  }
}

class _SaleListTile extends StatelessWidget {
  const _SaleListTile({required this.sale, required this.onTap});

  final SaleListRow sale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dt = DateTime.fromMillisecondsSinceEpoch(sale.createdAt);
    final time =
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    final isCancelled = sale.status == SaleStatus.cancelled;
    final isCompact = context.isCompactScreen;

    final receipt = sale.receiptNumber ?? 'Vente #${sale.id}';
    final titleWidget = Text(
      receipt,
      softWrap: true,
      style: TextStyle(
        fontWeight: FontWeight.w600,
        decoration: isCancelled ? TextDecoration.lineThrough : null,
      ),
    );

    final statusLabel = switch (sale.status) {
      SaleStatus.completed => null,
      SaleStatus.cancelled => 'Annulée',
      SaleStatus.draft => 'Brouillon',
      SaleStatus.pending => 'En attente caisse',
      SaleStatus.processing => 'En caisse',
      SaleStatus.returned => 'Retournée',
      SaleStatus.partial => 'Partielle',
    };

    final detailsText = [
      time,
      if (sale.customerName != null) sale.customerName!,
      if (sale.sellerName != null) sale.sellerName!,
      if (statusLabel != null) statusLabel,
    ].join(' · ');

    final priceWidget = Text(
      formatFcfa(sale.totalAmount),
      style: (isCompact
              ? Theme.of(context).textTheme.titleSmall
              : Theme.of(context).textTheme.titleMedium)
          ?.copyWith(
        color: isCancelled
            ? Theme.of(context).colorScheme.outline
            : Theme.of(context).colorScheme.primary,
        fontWeight: FontWeight.w600,
      ),
    );

    if (isCompact) {
      return Card(
        child: ListTile(
          onTap: onTap,
          leading: CircleAvatar(
            backgroundColor: isCancelled
                ? Theme.of(context).colorScheme.errorContainer
                : Theme.of(context).colorScheme.primaryContainer,
            child: Icon(
              sale.saleType == SaleType.quick
                  ? Icons.flash_on
                  : Icons.receipt_long_outlined,
              color: Theme.of(context).colorScheme.onPrimaryContainer,
            ),
          ),
          title: titleWidget,
          subtitle: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  detailsText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              priceWidget,
            ],
          ),
        ),
      );
    }

    return Card(
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: isCancelled
              ? Theme.of(context).colorScheme.errorContainer
              : Theme.of(context).colorScheme.primaryContainer,
          child: Icon(
            sale.saleType == SaleType.quick
                ? Icons.flash_on
                : Icons.receipt_long_outlined,
            color: Theme.of(context).colorScheme.onPrimaryContainer,
          ),
        ),
        title: titleWidget,
        subtitle: Text(detailsText),
        trailing: priceWidget,
      ),
    );
  }
}
