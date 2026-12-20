import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../shared/components/app_desktop_data_table.dart';
import '../../../../shared/components/empty_list_placeholder.dart';
import '../../../auth/domain/entities/auth_entities.dart';
import '../../domain/entities/sale_entities.dart';
import '../bloc/sale_list_bloc.dart';

/// Vue Desktop ERP moderne et adaptative pour le listing des ventes.
class DesktopSaleListView extends StatefulWidget {
  const DesktopSaleListView({
    super.key,
    required this.session,
    required this.state,
    required this.searchController,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.onRefresh,
    required this.onNewSale,
    required this.onQuickSale,
    required this.onSaleTap,
    required this.canCreate,
  });

  final AuthSession session;
  final SaleListState state;
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final Future<void> Function() onRefresh;
  final VoidCallback onNewSale;
  final VoidCallback onQuickSale;
  final ValueChanged<int> onSaleTap;
  final bool canCreate;

  @override
  State<DesktopSaleListView> createState() => _DesktopSaleListViewState();
}

class _DesktopSaleListViewState extends State<DesktopSaleListView> {
  SaleType? _filterType;
  SaleStatus? _filterStatus;
  bool _cashQueueOnly = false;
  int _sortColumnIndex = 1; // 1 = Date & Heure
  bool _sortAscending = false; // Du plus récent au plus ancien par défaut (décroissant)

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final allSales = widget.state.sales;
    final cashQueueCount = allSales
        .where((s) =>
            s.status == SaleStatus.pending || s.status == SaleStatus.processing)
        .length;

    // Filtrage local en plus de la recherche du bloc
    final filteredSales = allSales.where((s) {
      if (_filterType != null && s.saleType != _filterType) return false;
      if (_cashQueueOnly) {
        return s.status == SaleStatus.pending ||
            s.status == SaleStatus.processing;
      }
      if (_filterStatus != null && s.status != _filterStatus) return false;
      return true;
    }).toList();

    // Tri explicite par colonne sélectionnée (par défaut Date & Heure, plus récent au plus ancien)
    filteredSales.sort((a, b) {
      int cmp = 0;
      switch (_sortColumnIndex) {
        case 0:
          final refA = a.receiptNumber ?? '#${a.id}';
          final refB = b.receiptNumber ?? '#${b.id}';
          cmp = refA.compareTo(refB);
          break;
        case 2:
          cmp = (a.customerName ?? '').compareTo(b.customerName ?? '');
          break;
        case 4:
          cmp = a.totalAmount.compareTo(b.totalAmount);
          break;
        case 1:
        default:
          cmp = a.createdAt.compareTo(b.createdAt);
          break;
      }
      if (cmp != 0) {
        return _sortAscending ? cmp : -cmp;
      }
      return _sortAscending ? a.id.compareTo(b.id) : b.id.compareTo(a.id);
    });

    // Calculs de synthèse (uniquement les ventes finalisées)
    final completedSales = allSales.where((s) => s.status == SaleStatus.completed);
    final totalRevenue = completedSales.fold<int>(0, (sum, s) => sum + s.totalAmount);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompactOrMedium = constraints.maxWidth < 900;

        return Container(
          color: scheme.surfaceContainerLowest.withValues(alpha: 0.5),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isCompactOrMedium ? AppSpacing.md : AppSpacing.xl,
              vertical: isCompactOrMedium ? AppSpacing.sm : AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Barre de commande supérieure Desktop
                _buildCommandHeader(context, theme, scheme, totalRevenue, allSales.length),

                const SizedBox(height: AppSpacing.md),

                // 2. Barre d'outils (Recherche + Filtres de type & statut)
                _buildToolbar(theme, scheme, cashQueueCount),

                const SizedBox(height: AppSpacing.md),

                // 3. Tableau de données moderne ERP
                Expanded(
                  child: _buildDataTable(context, theme, scheme, filteredSales),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCommandHeader(
    BuildContext context,
    ThemeData theme,
    ColorScheme scheme,
    int totalRevenue,
    int totalCount,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 800;

        final titleAndBadge = Row(
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm + 2),
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(
                Icons.point_of_sale_rounded,
                color: scheme.primary,
                size: 24,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: [
                      Text(
                        'Historique des Ventes',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          '$totalCount vente${totalCount > 1 ? 's' : ''}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Volume total : ${formatFcfa(totalRevenue)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.onSurfaceMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: widget.state.isRefreshing ? null : widget.onRefresh,
              tooltip: 'Actualiser la liste',
              icon: widget.state.isRefreshing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh_rounded, size: 20),
            ),
          ],
        );

        final actionButtons = widget.canCreate
            ? Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                alignment: WrapAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: widget.onQuickSale,
                    icon: const Icon(Icons.flash_on_rounded, size: 18),
                    label: const Text('Vente rapide'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFD97706),
                      side: BorderSide(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.6),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm + 2,
                      ),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: widget.onNewSale,
                    icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                    label: const Text('Nouvelle Vente (F2)'),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: AppSpacing.sm + 2,
                      ),
                    ),
                  ),
                ],
              )
            : const SizedBox.shrink();

        return Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: 0.4),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: isCompact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    titleAndBadge,
                    if (widget.canCreate) ...[
                      const SizedBox(height: AppSpacing.sm),
                      actionButtons,
                    ],
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: titleAndBadge),
                    if (widget.canCreate) actionButtons,
                  ],
                ),
        );
      },
    );
  }

  Widget _buildToolbar(ThemeData theme, ColorScheme scheme, int cashQueueCount) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 780;

        final searchField = SizedBox(
          height: 40,
          child: TextField(
            controller: widget.searchController,
            decoration: InputDecoration(
              hintText: 'Rechercher par n° de reçu, client…',
              hintStyle: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.onSurfaceMuted,
              ),
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon: widget.searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 18),
                      onPressed: widget.onClearSearch,
                    )
                  : null,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              filled: true,
              fillColor: scheme.surfaceContainerLowest,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
                borderSide: BorderSide(
                  color: scheme.outlineVariant.withValues(alpha: 0.5),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
                borderSide: BorderSide(
                  color: scheme.outlineVariant.withValues(alpha: 0.5),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
                borderSide: BorderSide(color: scheme.primary, width: 1.5),
              ),
            ),
            onChanged: widget.onSearchChanged,
          ),
        );

        final filterChips = Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilterChip(
              label: const Text('Toutes'),
              selected:
                  _filterType == null && _filterStatus == null && !_cashQueueOnly,
              onSelected: (_) {
                setState(() {
                  _filterType = null;
                  _filterStatus = null;
                  _cashQueueOnly = false;
                });
              },
              visualDensity: VisualDensity.compact,
            ),
            FilterChip(
              avatar: const Icon(
                Icons.point_of_sale_rounded,
                size: 14,
                color: Color(0xFF0B6E4F),
              ),
              label: Text('File Caisse ($cashQueueCount)'),
              selected: _cashQueueOnly,
              onSelected: (selected) {
                setState(() {
                  _cashQueueOnly = selected;
                  if (selected) _filterStatus = null;
                });
              },
              visualDensity: VisualDensity.compact,
            ),
            FilterChip(
              avatar: const Icon(Icons.receipt_long_outlined, size: 14),
              label: const Text('Standard'),
              selected: _filterType == SaleType.standard,
              onSelected: (selected) {
                setState(() {
                  _filterType = selected ? SaleType.standard : null;
                });
              },
              visualDensity: VisualDensity.compact,
            ),
            FilterChip(
              avatar: const Icon(
                Icons.flash_on_rounded,
                size: 14,
                color: Color(0xFFD97706),
              ),
              label: const Text('Rapide'),
              selected: _filterType == SaleType.quick,
              onSelected: (selected) {
                setState(() {
                  _filterType = selected ? SaleType.quick : null;
                });
              },
              visualDensity: VisualDensity.compact,
            ),
            FilterChip(
              avatar: const Icon(
                Icons.hourglass_top_rounded,
                size: 14,
                color: Color(0xFFD97706),
              ),
              label: const Text('En attente'),
              selected: _filterStatus == SaleStatus.pending,
              onSelected: (selected) {
                setState(() {
                  _cashQueueOnly = false;
                  _filterStatus = selected ? SaleStatus.pending : null;
                });
              },
              visualDensity: VisualDensity.compact,
            ),
            FilterChip(
              avatar: const Icon(
                Icons.sync_rounded,
                size: 14,
                color: Color(0xFF2563EB),
              ),
              label: const Text('En caisse'),
              selected: _filterStatus == SaleStatus.processing,
              onSelected: (selected) {
                setState(() {
                  _cashQueueOnly = false;
                  _filterStatus = selected ? SaleStatus.processing : null;
                });
              },
              visualDensity: VisualDensity.compact,
            ),
            FilterChip(
              avatar: const Icon(
                Icons.bookmark_border_rounded,
                size: 14,
                color: Color(0xFF64748B),
              ),
              label: const Text('Brouillons'),
              selected: _filterStatus == SaleStatus.draft,
              onSelected: (selected) {
                setState(() {
                  _cashQueueOnly = false;
                  _filterStatus = selected ? SaleStatus.draft : null;
                });
              },
              visualDensity: VisualDensity.compact,
            ),
            FilterChip(
              avatar: const Icon(
                Icons.assignment_return_rounded,
                size: 14,
                color: Color(0xFFE11D48),
              ),
              label: const Text('Retournées'),
              selected: _filterStatus == SaleStatus.returned,
              onSelected: (selected) {
                setState(() {
                  _cashQueueOnly = false;
                  _filterStatus = selected ? SaleStatus.returned : null;
                });
              },
              visualDensity: VisualDensity.compact,
            ),
            FilterChip(
              avatar: Icon(
                Icons.check_circle_outline_rounded,
                size: 14,
                color: AppColors.success,
              ),
              label: const Text('Finalisées'),
              selected: _filterStatus == SaleStatus.completed && !_cashQueueOnly,
              onSelected: (selected) {
                setState(() {
                  _cashQueueOnly = false;
                  _filterStatus = selected ? SaleStatus.completed : null;
                });
              },
              visualDensity: VisualDensity.compact,
            ),
            FilterChip(
              avatar: Icon(
                Icons.cancel_outlined,
                size: 14,
                color: AppColors.danger,
              ),
              label: const Text('Annulées'),
              selected: _filterStatus == SaleStatus.cancelled,
              onSelected: (selected) {
                setState(() {
                  _cashQueueOnly = false;
                  _filterStatus = selected ? SaleStatus.cancelled : null;
                });
              },
              visualDensity: VisualDensity.compact,
            ),
          ],
        );

        return Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: 0.3),
            ),
          ),
          child: isCompact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    searchField,
                    const SizedBox(height: AppSpacing.xs),
                    filterChips,
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(flex: 2, child: searchField),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(flex: 5, child: filterChips),
                  ],
                ),
        );
      },
    );
  }

  Widget _buildDataTable(
    BuildContext context,
    ThemeData theme,
    ColorScheme scheme,
    List<SaleListRow> sales,
  ) {
    if (sales.isEmpty) {
      return EmptyListPlaceholder(
        embedded: true,
        icon: Icons.receipt_long_outlined,
        title: 'Aucune vente trouvée',
        subtitle: widget.searchController.text.isNotEmpty
            ? 'Aucune transaction ne correspond à "${widget.searchController.text}"'
            : 'Enregistrez votre première vente avec le bouton ci-dessus.',
      );
    }

    final columns = [
      AppTableColumn(
        label: 'Réf. Vente',
        icon: Icons.tag_rounded,
        width: 230,
        minWidth: 210,
        isSorted: _sortColumnIndex == 0,
        sortAscending: _sortAscending,
        onSort: () {
          setState(() {
            if (_sortColumnIndex == 0) {
              _sortAscending = !_sortAscending;
            } else {
              _sortColumnIndex = 0;
              _sortAscending = true;
            }
          });
        },
      ),
      AppTableColumn(
        label: 'Date & Heure',
        icon: Icons.access_time_rounded,
        width: 170,
        isSorted: _sortColumnIndex == 1,
        sortAscending: _sortAscending,
        onSort: () {
          setState(() {
            if (_sortColumnIndex == 1) {
              _sortAscending = !_sortAscending;
            } else {
              _sortColumnIndex = 1;
              _sortAscending = false; // Plus récent d'abord !
            }
          });
        },
      ),
      AppTableColumn(
        label: 'Client',
        icon: Icons.person_outline_rounded,
        flex: 2,
        minWidth: 180,
        isSorted: _sortColumnIndex == 2,
        sortAscending: _sortAscending,
        onSort: () {
          setState(() {
            if (_sortColumnIndex == 2) {
              _sortAscending = !_sortAscending;
            } else {
              _sortColumnIndex = 2;
              _sortAscending = true;
            }
          });
        },
      ),
      const AppTableColumn(
        label: 'Type',
        icon: Icons.category_outlined,
        width: 120,
      ),
      AppTableColumn(
        label: 'Montant Total',
        icon: Icons.monetization_on_outlined,
        width: 150,
        alignment: Alignment.centerRight,
        textAlign: TextAlign.right,
        isSorted: _sortColumnIndex == 4,
        sortAscending: _sortAscending,
        onSort: () {
          setState(() {
            if (_sortColumnIndex == 4) {
              _sortAscending = !_sortAscending;
            } else {
              _sortColumnIndex = 4;
              _sortAscending = false;
            }
          });
        },
      ),
      const AppTableColumn(
        label: 'Statut',
        icon: Icons.check_circle_outline_rounded,
        width: 130,
        alignment: Alignment.center,
      ),
      const AppTableColumn(
        label: 'Action',
        width: 80,
        alignment: Alignment.center,
      ),
    ];

    final rows = sales.map((sale) {
      final isCancelled = sale.status == SaleStatus.cancelled;
      final dt = DateTime.fromMillisecondsSinceEpoch(sale.createdAt);
      final formattedDate = AppDateFormatter.formatDateTime(dt);
      final receiptLabel = sale.receiptNumber ?? '#${sale.id}';

      return AppTableRow(
        onTap: () => widget.onSaleTap(sale.id),
        cells: [
          // 1. Reçu
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                sale.saleType == SaleType.quick
                    ? Icons.flash_on_rounded
                    : Icons.receipt_long_rounded,
                size: 16,
                color: isCancelled
                    ? AppColors.onSurfaceMuted
                    : (sale.saleType == SaleType.quick
                        ? const Color(0xFFD97706)
                        : scheme.primary),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  receiptLabel,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    decoration: isCancelled ? TextDecoration.lineThrough : null,
                    color: isCancelled ? AppColors.onSurfaceMuted : scheme.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),

          // 2. Date
          Text(
            formattedDate,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppColors.onSurfaceMuted,
              fontSize: 13,
            ),
          ),

          // 3. Client
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: scheme.primaryContainer.withValues(alpha: 0.5),
                child: Text(
                  (sale.customerName?.isNotEmpty ?? false)
                      ? sale.customerName![0].toUpperCase()
                      : 'C',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: scheme.primary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  sale.customerName ?? 'Client comptant',
                  style: TextStyle(
                    fontWeight: sale.customerName != null ? FontWeight.w600 : FontWeight.w400,
                    color: sale.customerName != null ? scheme.onSurface : AppColors.onSurfaceMuted,
                    fontSize: 13,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),

          // 4. Type
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: sale.saleType == SaleType.quick
                  ? const Color(0xFFFEF3C7)
                  : scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Text(
              sale.saleType == SaleType.quick ? 'Vente rapide' : 'Standard',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: sale.saleType == SaleType.quick
                    ? const Color(0xFFB45309)
                    : scheme.onSurfaceVariant,
              ),
            ),
          ),

          // 5. Montant Total
          Text(
            formatFcfa(sale.totalAmount),
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              fontSize: 14,
              color: isCancelled ? AppColors.onSurfaceMuted : scheme.primary,
              decoration: isCancelled ? TextDecoration.lineThrough : null,
            ),
          ),

          // 6. Statut
          _buildStatusBadge(sale.status, scheme),

          // 7. Action
          IconButton(
            onPressed: () => widget.onSaleTap(sale.id),
            tooltip: 'Voir les détails de la vente',
            icon: const Icon(Icons.arrow_forward_rounded, size: 18),
            visualDensity: VisualDensity.compact,
          ),
        ],
      );
    }).toList();

    return AppDesktopDataTable(
      columns: columns,
      rows: rows,
      itemsPerPage: 15,
      minWidth: 940,
    );
  }

  Widget _buildStatusBadge(SaleStatus status, ColorScheme cs) {
    final (Color color, IconData icon, String label) = switch (status) {
      SaleStatus.completed => (AppColors.success, Icons.check_circle_rounded, 'Validée'),
      SaleStatus.cancelled => (AppColors.danger, Icons.close_rounded, 'Annulée'),
      SaleStatus.draft => (const Color(0xFF64748B), Icons.bookmark_border_rounded, 'Brouillon'),
      SaleStatus.pending => (const Color(0xFFD97706), Icons.hourglass_top_rounded, 'En attente'),
      SaleStatus.processing => (const Color(0xFF2563EB), Icons.sync_rounded, 'En caisse'),
      SaleStatus.returned => (const Color(0xFFE11D48), Icons.assignment_return_rounded, 'Retournée'),
      SaleStatus.partial => (const Color(0xFFF59E0B), Icons.pie_chart_outline_rounded, 'Partielle'),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(
          color: color.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
