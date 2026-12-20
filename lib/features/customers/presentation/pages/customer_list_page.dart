import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/responsive/breakpoints.dart';
import '../../../../core/responsive/responsive_builder.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/components/empty_list_placeholder.dart';
import '../../../../shared/components/skeleton_loaders.dart';
import '../../../../shared/enums/permission.dart';
import '../../../../shared/guards/permission_guard.dart';
import '../../../auth/domain/entities/auth_entities.dart';
import '../../domain/entities/customer_entities.dart';
import '../bloc/customer_list_bloc.dart';
import 'customer_detail_page.dart';
import 'customer_form_page.dart';
import '../../../voice_input/presentation/widgets/voice_assistant_fab.dart';
import '../widgets/desktop_customer_list_view.dart';

class CustomerListPage extends StatefulWidget {
  const CustomerListPage({
    super.key,
    required this.session,
  });

  final AuthSession session;

  @override
  State<CustomerListPage> createState() => _CustomerListPageState();
}

class _CustomerListPageState extends State<CustomerListPage> {
  final _searchController = TextEditingController();

  bool get _canWrite => PermissionGuard.can(
        widget.session.user.permissions,
        Permission.customersWrite,
      );

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      builder: (context, screenType) {
        final isDesktop = Breakpoints.useDataTable(MediaQuery.sizeOf(context).width);

        if (isDesktop) {
          return BlocBuilder<CustomerListBloc, CustomerListState>(
            builder: (context, state) {
              if (state.status == CustomerListStatus.initial && state.customers.isEmpty) {
                return const Scaffold(body: SaleListSkeleton());
              }
              return Scaffold(
                body: DesktopCustomerListView(
                  session: widget.session,
                  state: state,
                  searchController: _searchController,
                  onSearchChanged: (value) {
                    setState(() {});
                    context.read<CustomerListBloc>().add(CustomerListSearchChanged(value));
                  },
                  onClearSearch: () {
                    _searchController.clear();
                    context.read<CustomerListBloc>().add(const CustomerListSearchChanged(''));
                    setState(() {});
                  },
                  onRefresh: () async {
                    context.read<CustomerListBloc>().add(const CustomerListRefreshRequested());
                    await context.read<CustomerListBloc>().stream.firstWhere(
                          (s) => s.status == CustomerListStatus.ready && !s.isRefreshing,
                        );
                  },
                  onNewCustomer: () => _openCreate(context),
                  onCustomerTap: (id) => _openDetail(context, id),
                  onDebtFilterToggled: (v) {
                    context.read<CustomerListBloc>().add(CustomerListDebtFilterToggled(v));
                  },
                  onSortSelected: (sort) {
                    context.read<CustomerListBloc>().add(CustomerListSortChanged(sort));
                  },
                  canWrite: _canWrite,
                ),
              );
            },
          );
        }

        // --- RENDU MOBILE STRICTEMENT IDENTIQUE ET PRÉSERVÉ ---
        return Scaffold(
          body: Column(
            children: [
              BlocBuilder<CustomerListBloc, CustomerListState>(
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _searchController,
                            decoration: InputDecoration(
                              hintText: 'Rechercher un client…',
                              prefixIcon: const Icon(Icons.search),
                              suffixIcon: _searchController.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear),
                                      onPressed: () {
                                        _searchController.clear();
                                        context.read<CustomerListBloc>().add(
                                              const CustomerListSearchChanged(
                                                '',
                                              ),
                                            );
                                        setState(() {});
                                      },
                                    )
                                  : null,
                            ),
                            onChanged: (value) {
                              setState(() {});
                              context.read<CustomerListBloc>().add(
                                    CustomerListSearchChanged(value),
                                  );
                            },
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          const _FilterBar(),
                        ],
                      ),
                    );
                  },
                ),
                Expanded(
                  child: BlocBuilder<CustomerListBloc, CustomerListState>(
                    builder: (context, state) {
                      if (state.status == CustomerListStatus.initial &&
                          state.customers.isEmpty) {
                        return const SaleListSkeleton();
                      }
                      if (state.status == CustomerListStatus.failure) {
                        return Center(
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
                                      .read<CustomerListBloc>()
                                      .add(const CustomerListLoadRequested()),
                                  child: const Text('Réessayer'),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      return RefreshIndicator(
                        onRefresh: () async {
                          context.read<CustomerListBloc>().add(
                                const CustomerListRefreshRequested(),
                              );
                          await context
                              .read<CustomerListBloc>()
                              .stream
                              .firstWhere(
                                (s) =>
                                    s.status == CustomerListStatus.ready &&
                                    !s.isRefreshing,
                              );
                        },
                        child: _CustomerListBody(
                          state: state,
                          onCustomerTap: (id) => _openDetail(context, id),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            floatingActionButton: VoiceAwareFabColumn(
              session: widget.session,
              heroTag: 'voice_fab_customers',
              actionButtons: _canWrite
                  ? [
                      FloatingActionButton.extended(
                        heroTag: 'new_customer',
                        onPressed: () => _openCreate(context),
                        icon: const Icon(Icons.person_add_outlined),
                        label: const Text('Nouveau client'),
                      ),
                    ]
                  : const [],
            ),
          );
        },
      );
  }

  Future<void> _openCreate(BuildContext context) async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CustomerFormPage(session: widget.session),
      ),
    );
    if (created == true && context.mounted) {
      context.read<CustomerListBloc>().add(const CustomerListLocalRefreshRequested());
    }
  }

  Future<void> _openDetail(BuildContext context, int customerId) async {
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CustomerDetailPage(
          session: widget.session,
          customerId: customerId,
        ),
      ),
    );
    if (updated == true && context.mounted) {
      context.read<CustomerListBloc>().add(const CustomerListLocalRefreshRequested());
    }
  }
}

class _CustomerListBody extends StatelessWidget {
  const _CustomerListBody({
    required this.state,
    required this.onCustomerTap,
  });

  final CustomerListState state;
  final void Function(int customerId) onCustomerTap;

  @override
  Widget build(BuildContext context) {
    if (state.customers.isEmpty) {
      return EmptyListPlaceholder(
        embedded: true,
        icon: Icons.people_outline,
        title: 'Aucun client trouvé',
        subtitle: 'Créez votre premier client avec le bouton +',
      );
    }

    final showBanner =
        state.debtorsOverview != null && state.showDebtorsOverview;

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        context.isCompactScreen ? 110.0 : AppSpacing.md,
      ),
      itemCount: state.customers.length + (showBanner ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) {
        if (showBanner && index == 0) {
          return _DebtorsBanner(overview: state.debtorsOverview!);
        }
        final customerIndex = showBanner ? index - 1 : index;
        final customer = state.customers[customerIndex];
        return _CustomerListTile(
          customer: customer,
          onTap: () => onCustomerTap(customer.id),
        );
      },
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CustomerListBloc, CustomerListState>(
      builder: (context, state) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              FilterChip(
                label: const Text('Débiteurs'),
                selected: state.filters.hasDebtOnly,
                onSelected: (v) => context.read<CustomerListBloc>().add(
                      CustomerListDebtFilterToggled(v),
                    ),
              ),
              const SizedBox(width: AppSpacing.sm),
              PopupMenuButton<CustomerSort>(
                tooltip: 'Trier',
                onSelected: (sort) => context.read<CustomerListBloc>().add(
                      CustomerListSortChanged(sort),
                    ),
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: CustomerSort.name,
                    child: Text('Nom'),
                  ),
                  PopupMenuItem(
                    value: CustomerSort.debt,
                    child: Text('Dette'),
                  ),
                  PopupMenuItem(
                    value: CustomerSort.lastActivity,
                    child: Text('Dernière activité'),
                  ),
                ],
                child: Chip(
                  avatar: const Icon(Icons.sort, size: 18),
                  label: Text(_sortLabel(state.filters.sort)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  static String _sortLabel(CustomerSort sort) => switch (sort) {
        CustomerSort.name => 'Tri : nom',
        CustomerSort.debt => 'Tri : dette',
        CustomerSort.lastActivity => 'Tri : activité',
      };
}

class _DebtorsBanner extends StatelessWidget {
  const _DebtorsBanner({required this.overview});

  final DebtorsOverview overview;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.danger.withValues(alpha: 0.08),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Icon(
              Icons.account_balance_wallet_outlined,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${overview.debtorCount} débiteur(s)',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    'Total dû : ${formatFcfa(overview.totalDebt)}',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomerListTile extends StatelessWidget {
  const _CustomerListTile({
    required this.customer,
    required this.onTap,
  });

  final Customer customer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final initial =
        customer.name.isNotEmpty ? customer.name[0].toUpperCase() : '?';
    final hasDebt = customer.hasDebt;
    final isCompact = context.isCompactScreen;

    final cardBorderColor = hasDebt
        ? (customer.isCriticalDebt
            ? Theme.of(context).colorScheme.error
            : AppColors.warning)
        : null;

    if (isCompact && hasDebt) {
      return Card(
        clipBehavior: Clip.antiAlias,
        child: Container(
          decoration: cardBorderColor != null
              ? BoxDecoration(
                  border: Border(
                    left: BorderSide(
                      color: cardBorderColor,
                      width: 5.5,
                    ),
                  ),
                )
              : null,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: Theme.of(context).colorScheme.errorContainer,
                    child: Text(
                      initial,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onErrorContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                customer.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.xs,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: customer.isCriticalDebt
                                    ? Theme.of(context).colorScheme.errorContainer
                                    : Theme.of(context).colorScheme.tertiaryContainer,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'EN DETTE',
                                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                      color: customer.isCriticalDebt
                                          ? Theme.of(context).colorScheme.onErrorContainer
                                          : Theme.of(context).colorScheme.onTertiaryContainer,
                                    ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                customer.phone != null && customer.phone!.isNotEmpty
                                    ? customer.phone!
                                    : 'Pas de numéro',
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                                    ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  formatFcfa(customer.balanceDue),
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: customer.isCriticalDebt
                                            ? Theme.of(context).colorScheme.error
                                            : AppColors.warning,
                                      ),
                                ),
                                if (customer.isCriticalDebt) ...[
                                  const SizedBox(width: 4),
                                  Text(
                                    '(Critique)',
                                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                          color: Theme.of(context).colorScheme.error,
                                          fontWeight: FontWeight.bold,
                                        ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [
                            if (customer.isShared) 'Partagé',
                            '${customer.purchaseCount} achat(s)',
                          ].join(' · '),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: cardBorderColor != null
            ? BoxDecoration(
                border: Border(
                  left: BorderSide(
                    color: cardBorderColor,
                    width: 5.5,
                  ),
                ),
              )
            : null,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: hasDebt
                      ? Theme.of(context).colorScheme.errorContainer
                      : Theme.of(context).colorScheme.primaryContainer,
                  child: Text(
                    initial,
                    style: TextStyle(
                      color: hasDebt
                          ? Theme.of(context).colorScheme.onErrorContainer
                          : Theme.of(context).colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              customer.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: hasDebt ? FontWeight.bold : FontWeight.normal,
                              ),
                            ),
                          ),
                          if (hasDebt) ...[
                            const SizedBox(width: AppSpacing.xs),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.xs,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: customer.isCriticalDebt
                                    ? Theme.of(context).colorScheme.errorContainer
                                    : Theme.of(context).colorScheme.tertiaryContainer,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'EN DETTE',
                                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                      color: customer.isCriticalDebt
                                          ? Theme.of(context).colorScheme.onErrorContainer
                                          : Theme.of(context).colorScheme.onTertiaryContainer,
                                    ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        [
                          if (customer.isShared) 'Partagé',
                          if (customer.phone != null && customer.phone!.isNotEmpty)
                            customer.phone!,
                          '${customer.purchaseCount} achat(s)',
                        ].join(' · '),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                if (hasDebt)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        formatFcfa(customer.balanceDue),
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: customer.isCriticalDebt
                                  ? Theme.of(context).colorScheme.error
                                  : AppColors.warning,
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      if (customer.isCriticalDebt)
                        Text(
                          'Critique',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: Theme.of(context).colorScheme.error,
                              ),
                        ),
                    ],
                  )
                else
                  Icon(
                    Icons.chevron_right,
                    color: Theme.of(context).colorScheme.outline,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
