import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/di/injection_container.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/errors/exception_mapper.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/components/action_feedback.dart';
import '../../../../shared/components/empty_list_placeholder.dart';
import '../../../../shared/components/skeleton_loaders.dart';
import '../../../../shared/components/app_header_actions.dart';
import '../../../../shared/enums/permission.dart';
import '../../../../shared/guards/permission_guard.dart';
import '../../../auth/domain/entities/auth_entities.dart';
import '../../domain/entities/expense_entities.dart';
import '../../domain/services/expense_filter.dart';
import '../../domain/usecases/expense_usecases.dart';
import '../bloc/expenses_bloc.dart';
import 'expense_categories_page.dart';
import 'expense_detail_page.dart';
import 'expense_form_page.dart';
import '../services/expense_pdf_exporter.dart';
import '../../../help/presentation/widgets/module_help_button.dart';
import '../../../../core/responsive/breakpoints.dart';
import '../../../../core/responsive/responsive_builder.dart';
import '../widgets/desktop_expenses_view.dart';

class ExpensesPage extends StatelessWidget {
  const ExpensesPage({super.key, required this.session});

  final AuthSession session;

  @override
  Widget build(BuildContext context) {
    ensureExpensesDependencies();

    return BlocProvider(
      create: (_) => ExpensesBloc(
        listExpenses: sl<ListExpenses>(),
        getSummary: sl<GetExpenseSummary>(),
        listCategories: sl<ListExpenseCategories>(),
        createExpense: sl<CreateExpense>(),
        deleteExpense: sl<DeleteExpense>(),
        syncFromRemote: sl<SyncExpensesFromRemote>(),
        generateRecurring: sl<GenerateRecurringExpenses>(),
        session: session,
      )..add(const ExpensesLoadRequested()),
      child: const _ExpensesView(),
    );
  }
}

class _ExpensesView extends StatefulWidget {
  const _ExpensesView();

  @override
  State<_ExpensesView> createState() => _ExpensesViewState();
}

class _ExpensesViewState extends State<_ExpensesView> {
  final TextEditingController _searchController = TextEditingController();
  ExpenseFilterCriteria _criteria = const ExpenseFilterCriteria();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearMobileFilters() {
    setState(() {
      _searchController.clear();
      _criteria = const ExpenseFilterCriteria();
    });
  }

  @override
  Widget build(BuildContext context) {
    final canCreate = PermissionGuard.can(
      context.read<ExpensesBloc>().session.user.permissions,
      Permission.expensesCreate,
    );
    final isDesktop =
        Breakpoints.useDataTable(MediaQuery.sizeOf(context).width);

    if (isDesktop) {
      return Scaffold(
        body: BlocBuilder<ExpensesBloc, ExpensesState>(
          builder: (context, state) {
            if (state.status == ExpensesStatus.loading &&
                state.summary == null) {
              return const SaleListSkeleton();
            }
            if (state.status == ExpensesStatus.failure &&
                state.summary == null) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(state.errorMessage ?? 'Erreur'),
                    const SizedBox(height: AppSpacing.md),
                    FilledButton(
                      onPressed: () => context
                          .read<ExpensesBloc>()
                          .add(const ExpensesLoadRequested()),
                      child: const Text('Réessayer'),
                    ),
                  ],
                ),
              );
            }

            return DesktopExpensesView(
              session: context.read<ExpensesBloc>().session,
              state: state,
              canCreate: canCreate,
              onRefresh: () async {
                context.read<ExpensesBloc>().add(const ExpensesLoadRequested());
              },
              onOpenForm: () => _openForm(context),
              onOpenCategories: () => _openCategories(context),
              onExportPdf: (filtered) => _exportPdf(context, filtered),
              onOpenDetail: (expense) async {
                final changed = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => ExpenseDetailPage(
                      session: context.read<ExpensesBloc>().session,
                      expenseId: expense.id,
                    ),
                  ),
                );
                if (changed == true && context.mounted) {
                  context
                      .read<ExpensesBloc>()
                      .add(const ExpensesLoadRequested());
                }
              },
            );
          },
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dépenses'),
        actions: [
          const ModuleHelpButton(articleId: 'expenses'),
          IconButton(
            icon: const Icon(Icons.category_outlined),
            tooltip: 'Catégories & budgets',
            onPressed: () => _openCategories(context),
          ),
          IconButton(
            icon: const Icon(Icons.picture_as_pdf_outlined),
            tooltip: 'Exporter PDF',
            onPressed: () {
              final state = context.read<ExpensesBloc>().state;
              final filtered =
                  applyExpenseFilterAndSort(state.expenses, _criteria);
              _exportPdf(context, filtered);
            },
          ),
          if (canCreate)
            IconButton(
              icon: const Icon(Icons.add),
              onPressed: () => _openForm(context),
            ),
          const AppHeaderActions(),
        ],
      ),
      body: BlocBuilder<ExpensesBloc, ExpensesState>(
        builder: (context, state) {
          if (state.status == ExpensesStatus.loading && state.summary == null) {
            return const SaleListSkeleton();
          }
          if (state.status == ExpensesStatus.failure && state.summary == null) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(state.errorMessage ?? 'Erreur'),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton(
                    onPressed: () => context
                        .read<ExpensesBloc>()
                        .add(const ExpensesLoadRequested()),
                    child: const Text('Réessayer'),
                  ),
                ],
              ),
            );
          }

          final summary = state.summary;
          final filteredExpenses =
              applyExpenseFilterAndSort(state.expenses, _criteria);
          final filteredTotal =
              filteredExpenses.fold<int>(0, (sum, e) => sum + e.amount);

          return Stack(
            children: [
              RefreshIndicator(
                onRefresh: () async {
                  context.read<ExpensesBloc>().add(const ExpensesLoadRequested());
                },
                child: ResponsivePage(
                  padding: EdgeInsets.zero,
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.md,
                      AppSpacing.md,
                      context.isCompactScreen ? 110.0 : AppSpacing.md,
                    ),
                    children: [
                      if (summary != null) ...[
                        _SummaryCards(summary: summary),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      _MobileExpensesFilterBar(
                        searchController: _searchController,
                        criteria: _criteria,
                        categories: state.categories,
                        filteredCount: filteredExpenses.length,
                        filteredTotal: filteredTotal,
                        onQueryChanged: (q) => setState(
                          () => _criteria = _criteria.copyWith(query: q),
                        ),
                        onCategoryChanged: (catId) => setState(
                          () => _criteria = catId == null
                              ? _criteria.copyWith(clearCategoryId: true)
                              : _criteria.copyWith(categoryId: catId),
                        ),
                        onPaymentMethodChanged: (method) => setState(
                          () => _criteria = method == null
                              ? _criteria.copyWith(clearPaymentMethod: true)
                              : _criteria.copyWith(paymentMethod: method),
                        ),
                        onStatusChanged: (status) => setState(
                          () => _criteria = status == null
                              ? _criteria.copyWith(clearStatus: true)
                              : _criteria.copyWith(status: status),
                        ),
                        onClear: _clearMobileFilters,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Dépenses récentes',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (filteredExpenses.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.xl,
                          ),
                          child: EmptyListPlaceholder(
                            icon: _criteria.hasActiveFilters
                                ? Icons.filter_alt_off_outlined
                                : Icons.receipt_outlined,
                            title: _criteria.hasActiveFilters
                                ? 'Aucune dépense pour ces filtres'
                                : 'Aucune dépense enregistrée',
                          ),
                        )
                      else
                        ...filteredExpenses.map(
                          (expense) => _ExpenseTile(
                            expense: expense,
                            session: context.read<ExpensesBloc>().session,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (state.status == ExpensesStatus.refreshing)
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: LinearProgressIndicator(),
                ),
            ],
          );
        },
      ),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              onPressed: () => _openForm(context),
              icon: const Icon(Icons.add),
              label: const Text('Dépense'),
            )
          : null,
    );
  }

  Future<void> _openForm(BuildContext context) async {
    final bloc = context.read<ExpensesBloc>();
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ExpenseFormPage(
          session: bloc.session,
          categories: bloc.state.categories,
        ),
      ),
    );
    if (created == true && context.mounted) {
      context.read<ExpensesBloc>().add(const ExpensesLoadRequested());
    }
  }

  Future<void> _openCategories(BuildContext context) async {
    final bloc = context.read<ExpensesBloc>();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ExpenseCategoriesPage(session: bloc.session),
      ),
    );
    if (context.mounted) {
      context.read<ExpensesBloc>().add(const ExpensesLoadRequested());
    }
  }

  Future<void> _exportPdf(
    BuildContext context,
    List<Expense> expensesToExport,
  ) async {
    final bloc = context.read<ExpensesBloc>();
    final state = bloc.state;
    try {
      await sl<ExpensePdfExporter>().sharePdf(
        shopName: bloc.session.shop.name,
        expenses: expensesToExport,
        summary: state.summary,
      );
    } catch (error) {
      if (!context.mounted) return;
      ActionFeedback.showErrorMessage(
        context,
        'Export impossible : ${friendlyErrorMessage(error)}',
      );
    }
  }
}

class _SummaryCards extends StatelessWidget {
  const _SummaryCards({required this.summary});

  final ExpenseSummary summary;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _KpiCard(
                label: 'Aujourd\'hui',
                value: formatFcfa(summary.today.totalAmount),
                subtitle: '${summary.today.expenseCount} dépense(s)',
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _KpiCard(
                label: 'Cette semaine',
                value: formatFcfa(summary.week.totalAmount),
                subtitle: '${summary.week.expenseCount} dépense(s)',
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: _KpiCard(
                label: 'Ce mois',
                value: formatFcfa(summary.month.totalAmount),
                subtitle: '${summary.month.expenseCount} dépense(s)',
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _KpiCard(
                label: 'Caisse estimée',
                value: formatFcfa(summary.estimatedCashBalance),
                subtitle:
                    'Encaissé ${formatFcfa(summary.cashCollectedToday)} · '
                    'Sorties ${formatFcfa(summary.cashExpensesToday)}',
                highlight: true,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.subtitle,
    this.highlight = false,
  });

  final String label;
  final String value;
  final String subtitle;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: AppSpacing.xs),
            Text(
              value,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: highlight
                        ? Theme.of(context).colorScheme.primary
                        : null,
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _ExpenseTile extends StatelessWidget {
  const _ExpenseTile({required this.expense, required this.session});

  final Expense expense;
  final AuthSession session;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        title: Row(
          children: [
            Expanded(child: Text(expense.title)),
            if (expense.repeatSchedule != ExpenseRepeatSchedule.none)
              Padding(
                padding: const EdgeInsets.only(left: AppSpacing.xs),
                child: Icon(
                  Icons.repeat,
                  size: 16,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
          ],
        ),
        subtitle: Text(
          '${expense.categoryName ?? 'Sans catégorie'} · '
          '${expense.paymentMethod.label} · ${expense.status.label}',
        ),
        trailing: Text(
          formatFcfa(expense.amount),
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: Theme.of(context).colorScheme.error,
              ),
        ),
        onTap: () async {
          final changed = await Navigator.of(context).push<bool>(
            MaterialPageRoute(
              builder: (_) => ExpenseDetailPage(
                session: session,
                expenseId: expense.id,
              ),
            ),
          );
          if (changed == true && context.mounted) {
            context.read<ExpensesBloc>().add(const ExpensesLoadRequested());
          }
        },
      ),
    );
  }
}

class _MobileExpensesFilterBar extends StatelessWidget {
  const _MobileExpensesFilterBar({
    required this.searchController,
    required this.criteria,
    required this.categories,
    required this.filteredCount,
    required this.filteredTotal,
    required this.onQueryChanged,
    required this.onCategoryChanged,
    required this.onPaymentMethodChanged,
    required this.onStatusChanged,
    required this.onClear,
  });

  final TextEditingController searchController;
  final ExpenseFilterCriteria criteria;
  final List<ExpenseCategory> categories;
  final int filteredCount;
  final int filteredTotal;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<int?> onCategoryChanged;
  final ValueChanged<ExpensePaymentMethod?> onPaymentMethodChanged;
  final ValueChanged<ExpenseStatus?> onStatusChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: searchController,
          onChanged: onQueryChanged,
          decoration: InputDecoration(
            hintText: 'Rechercher libellé, fournisseur, facture...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: searchController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear_rounded),
                    onPressed: () {
                      searchController.clear();
                      onQueryChanged('');
                    },
                  )
                : null,
            border: const OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              DropdownButton<int?>(
                value: criteria.categoryId,
                hint: const Text('Catégorie'),
                underline: const SizedBox.shrink(),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('Toutes catégories'),
                  ),
                  ...categories.map(
                    (c) => DropdownMenuItem<int?>(
                      value: c.id,
                      child: Text(c.name),
                    ),
                  ),
                ],
                onChanged: onCategoryChanged,
              ),
              const SizedBox(width: AppSpacing.sm),
              DropdownButton<ExpensePaymentMethod?>(
                value: criteria.paymentMethod,
                hint: const Text('Paiement'),
                underline: const SizedBox.shrink(),
                items: [
                  const DropdownMenuItem<ExpensePaymentMethod?>(
                    value: null,
                    child: Text('Tous paiements'),
                  ),
                  ...ExpensePaymentMethod.values.map(
                    (m) => DropdownMenuItem<ExpensePaymentMethod?>(
                      value: m,
                      child: Text(m.label),
                    ),
                  ),
                ],
                onChanged: onPaymentMethodChanged,
              ),
              const SizedBox(width: AppSpacing.sm),
              DropdownButton<ExpenseStatus?>(
                value: criteria.status,
                hint: const Text('Statut'),
                underline: const SizedBox.shrink(),
                items: [
                  const DropdownMenuItem<ExpenseStatus?>(
                    value: null,
                    child: Text('Tous statuts'),
                  ),
                  ...ExpenseStatus.values.map(
                    (s) => DropdownMenuItem<ExpenseStatus?>(
                      value: s,
                      child: Text(s.label),
                    ),
                  ),
                ],
                onChanged: onStatusChanged,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            Text(
              '$filteredCount dépense(s) · ${formatFcfa(filteredTotal)}',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: cs.onSurfaceVariant, fontWeight: FontWeight.w600),
            ),
            const Spacer(),
            if (criteria.hasActiveFilters)
              TextButton.icon(
                onPressed: onClear,
                icon: const Icon(Icons.clear_all, size: 16),
                label: const Text('Effacer'),
              ),
          ],
        ),
      ],
    );
  }
}
