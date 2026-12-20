import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../app/di/injection_container.dart';
import '../../../../app/pages/api_settings_page.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../app/theme/device_style_guide.dart';
import '../../../../core/licensing/domain/module_access_guard.dart';
import '../../../../core/security/production_message_policy.dart';
import '../../../../shared/components/adaptive_modal.dart';
import '../../../../shared/components/app_page_container.dart';
import '../../../../shared/components/empty_list_placeholder.dart';
import '../../../../shared/components/feature_ui.dart';
import '../../../../shared/enums/permission.dart';
import '../../../../shared/enums/user_role.dart';
import '../../../../shared/guards/permission_guard.dart';
import '../../../audit/presentation/pages/audit_journal_page.dart';
import '../../../auth/domain/entities/auth_entities.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/widgets/identity_context_card.dart';
import '../../../calculators/presentation/pages/calculators_page.dart';
import '../../../cash_sessions/presentation/pages/cash_sessions_page.dart';
import '../../../debts/presentation/pages/forgiven_debts_page.dart';
import '../../../expenses/presentation/pages/expenses_page.dart';
import '../../../fx_exchange/presentation/fx_workspace_mode_controller.dart';
import '../../../fx_exchange/presentation/pages/fx_exchange_page.dart';
import '../../../help/presentation/pages/help_hub_page.dart';
import '../../../inventory/presentation/pages/stock_analysis_page.dart';
import '../../../notifications/presentation/pages/notification_settings_page.dart';
import '../../../procurement/presentation/pages/procurement_page.dart';
import '../../../rbac/presentation/pages/roles_catalog_page.dart';
import '../../../reports/presentation/pages/reports_page.dart';
import '../../../sales_analysis/presentation/pages/sales_analysis_page.dart';
import '../../../sales_orders/presentation/pages/sales_orders_page.dart';
import '../../../settings/presentation/pages/settings_page.dart';
import '../../../stock_transfer/presentation/pages/stock_transfer_page.dart';
import '../../../subscription/domain/entities/subscription_details.dart';
import '../../../subscription/domain/services/subscription_controller.dart';
import '../../../subscription/presentation/pages/subscription_page.dart';
import '../../../subscription/presentation/widgets/module_upsell_dialog.dart';
import '../../../sync/presentation/pages/sync_conflicts_page.dart';
import '../../../users/presentation/pages/user_list_page.dart';
import 'shop_list_page.dart';

class MorePage extends StatefulWidget {
  const MorePage({super.key, required this.session});

  final AuthSession session;

  @override
  State<MorePage> createState() => _MorePageState();
}

class _MorePageState extends State<MorePage> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  Set<String> _favoriteIds = {};

  String get _prefsKey => 'arike_more_favorites_${widget.session.user.id}';

  bool _can(Permission p) =>
      PermissionGuard.can(widget.session.user.permissions, p);

  bool get _canManageUsers => _can(Permission.usersRead);
  bool get _canViewRoles => _can(Permission.rbacRead);
  bool get _canManageShops =>
      _can(Permission.shopsSwitch) ||
      widget.session.user.role == UserRole.owner;
  bool get _canViewReports => _can(Permission.reportsRead);
  bool get _canManageSettings => _can(Permission.settingsRead);
  bool get _canManageAlerts => _can(Permission.settingsRead);
  bool get _canViewAudit => _can(Permission.auditRead);
  bool get _canViewDebts => _can(Permission.debtsRead);
  bool get _canViewExpenses => _can(Permission.expensesRead);
  bool get _canViewProcurement => _can(Permission.procurementRead);
  bool get _canViewSalesOrders => _can(Permission.salesOrdersRead);
  bool get _canViewStockTransfer => _can(Permission.inventoryTransferRead);
  bool get _canViewCashSessions => _can(Permission.cashSessionsRead);
  bool get _canManageSync => widget.session.user.role == UserRole.owner;
  bool get _canUseCalculators => _can(Permission.calculatorsUse);
  bool get _canViewFxExchange => _can(Permission.fxExchangeRead);
  bool get _canManageSubscription => widget.session.user.role == UserRole.owner;

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(_prefsKey);
    if (mounted && saved != null) {
      setState(() => _favoriteIds = saved.toSet());
    }
  }

  Future<void> _toggleFavorite(String id) async {
    final updated = Set<String>.from(_favoriteIds);
    if (!updated.add(id)) {
      updated.remove(id);
    }
    setState(() => _favoriteIds = updated);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_prefsKey, updated.toList());
  }

  void _openModuleIfAuthorized(
    BuildContext context, {
    required ArikeModule module,
    required String moduleTitle,
    required VoidCallback onNavigate,
  }) {
    ensureSubscriptionDependencies();
    final controller = sl<SubscriptionController>();

    if (controller.isModuleGranted(module)) {
      onNavigate();
    } else {
      ModuleUpsellDialog.show(
        context,
        moduleName: moduleTitle,
        requiredPlanName: controller.getRequiredPlanForModule(module),
        currentPlanName: controller.details.planName,
      );
    }
  }

  void _pushPage(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    ensureSubscriptionDependencies();
    final subController = sl<SubscriptionController>();
    final deviceStyle = DeviceStyleGuide.of(context);

    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, state) {
        final activeSession =
            state is AuthAuthenticated ? state.session : widget.session;

        return ValueListenableBuilder<SubscriptionDetails>(
          valueListenable: subController,
          builder: (context, subDetails, _) {
            final sections = _buildSections(
              context,
              activeSession: activeSession,
              subController: subController,
              subDetails: subDetails,
            );

            final allItems = sections.expand((s) => s.items).toList();
            final favoriteItems = allItems
                .where((i) => !i.destructive && _favoriteIds.contains(i.id))
                .toList();

            final q = _searchQuery.toLowerCase();
            final filteredSections = <_MoreSection>[];
            for (final section in sections) {
              final matches = q.isEmpty
                  ? section.items
                  : section.items.where((item) {
                      return item.title.toLowerCase().contains(q) ||
                          item.subtitle.toLowerCase().contains(q) ||
                          item.keywords.any((k) => k.toLowerCase().contains(q));
                    }).toList();
              if (matches.isNotEmpty) {
                filteredSections.add(
                  _MoreSection(
                    title: section.title,
                    icon: section.icon,
                    items: matches,
                  ),
                );
              }
            }

            return AppPageContainer.readable(
              child: RefreshIndicator(
                onRefresh: () => subController.refreshFromRemote(),
                child: ListView(
                  padding: EdgeInsets.all(deviceStyle.horizontalPadding),
                  children: [
                    if (q.isEmpty) ...[
                      IdentityContextCard(
                        session: activeSession,
                        onChangeIdentity: () => _confirmChangeIdentity(context),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    TextField(
                      controller: _searchController,
                      onChanged: (v) =>
                          setState(() => _searchQuery = v.trim()),
                      decoration: InputDecoration(
                        hintText:
                            'Rechercher un module (caisse, dépenses, audit…)',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (q.isEmpty && favoriteItems.isNotEmpty) ...[
                      const _SectionHeader(
                        title: 'Favoris / Accès rapides',
                        icon: Icons.star_rounded,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        children: favoriteItems.map((item) {
                          return ActionChip(
                            avatar: Icon(item.icon, size: 18),
                            label: Text(item.title),
                            onPressed: item.onTap,
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                    if (filteredSections.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xl),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            EmptyListPlaceholder(
                              embedded: true,
                              topPadding: 0,
                              icon: Icons.search_off_rounded,
                              title: 'Aucun module trouvé',
                              subtitle:
                                  'Aucun module ne correspond à « $_searchQuery ».',
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            TextButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                              child: const Text('Effacer la recherche'),
                            ),
                          ],
                        ),
                      )
                    else
                      for (final section in filteredSections) ...[
                        _SectionHeader(
                          title: section.title,
                          icon: section.icon,
                        ),
                        for (final item in section.items)
                          ModuleActionTile(
                            icon: item.icon,
                            title: item.title,
                            subtitle: item.subtitle,
                            destructive: item.destructive,
                            isLocked: item.isLocked,
                            lockedBadgeText: item.lockedBadgeText,
                            trailing: item.destructive
                                ? null
                                : IconButton(
                                    icon: Icon(
                                      _favoriteIds.contains(item.id)
                                          ? Icons.star_rounded
                                          : Icons.star_outline_rounded,
                                      size: 20,
                                      color: _favoriteIds.contains(item.id)
                                          ? Colors.amber.shade700
                                          : Theme.of(context)
                                              .colorScheme
                                              .outline,
                                    ),
                                    tooltip: _favoriteIds.contains(item.id)
                                        ? 'Retirer des favoris'
                                        : 'Épingler aux favoris',
                                    onPressed: () => _toggleFavorite(item.id),
                                  ),
                            onTap: item.onTap,
                          ),
                      ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  List<_MoreSection> _buildSections(
    BuildContext context, {
    required AuthSession activeSession,
    required SubscriptionController subController,
    required SubscriptionDetails subDetails,
  }) {
    final reportsGranted = subController.isModuleGranted(ArikeModule.reports);
    final expensesGranted = subController.isModuleGranted(ArikeModule.expenses);
    final procurementGranted =
        subController.isModuleGranted(ArikeModule.purchases);
    final salesOrdersGranted =
        subController.isModuleGranted(ArikeModule.salesOrders);
    final multiShopGranted =
        subController.isModuleGranted(ArikeModule.multiShop);
    final fxGranted = subController.isModuleGranted(ArikeModule.fxExchange);

    return [
      if (_canManageSubscription)
        _MoreSection(
          title: 'Abonnement ARIKE',
          icon: Icons.workspace_premium_outlined,
          items: [
            _MoreModuleItem(
              id: 'subscription',
              icon: Icons.workspace_premium_outlined,
              title: 'Mon abonnement — ${subDetails.planName}',
              subtitle: subDetails.isRevoked
                  ? 'ACCÈS RÉVOQUÉ — Touchez pour réactiver votre offre'
                  : 'Offre active : ${subDetails.planName} (${subDetails.status}) · Expire le ${subDetails.expiresAt.day}/${subDetails.expiresAt.month}/${subDetails.expiresAt.year}',
              keywords: const ['forfait', 'licence', 'paiement', 'fedapay'],
              onTap: () => _pushPage(
                context,
                SubscriptionPage(
                  shopName: widget.session.shop.name,
                ),
              ),
            ),
          ],
        ),
      if (_canManageShops || _canManageUsers || _canViewRoles)
        _MoreSection(
          title: 'Mon Entreprise & Équipe',
          icon: Icons.domain_outlined,
          items: [
            if (_canManageShops)
              _MoreModuleItem(
                id: 'shops',
                icon: Icons.store_mall_directory_outlined,
                title: 'Mes boutiques',
                subtitle:
                    'Gérer vos boutiques ou touchez le nom en haut pour changer',
                keywords: const ['magasin', 'point de vente', 'succursale'],
                onTap: () =>
                    _pushPage(context, ShopListPage(session: activeSession)),
              ),
            if (_canManageUsers)
              _MoreModuleItem(
                id: 'users',
                icon: Icons.people_outline,
                title: 'Équipe',
                subtitle: 'Vendeurs, lecteurs et droits',
                keywords: const ['employé', 'caissier', 'utilisateur'],
                onTap: () =>
                    _pushPage(context, UserListPage(session: activeSession)),
              ),
            if (_canViewRoles)
              _MoreModuleItem(
                id: 'roles',
                icon: Icons.admin_panel_settings_outlined,
                title: 'Rôles & permissions',
                subtitle: 'Catalogue des rôles et droits',
                keywords: const ['rbac', 'accès', 'autorisations'],
                onTap: () => _pushPage(
                  context,
                  RolesCatalogPage(session: activeSession),
                ),
              ),
          ],
        ),
      if (_canViewReports ||
          _canViewExpenses ||
          _canViewProcurement ||
          _canViewSalesOrders ||
          _canViewStockTransfer)
        _MoreSection(
          title: 'Gestion Commerciale & Analyses',
          icon: Icons.analytics_outlined,
          items: [
            if (_canViewReports)
              _MoreModuleItem(
                id: 'reports',
                icon: Icons.insights_outlined,
                title: 'Statistiques',
                subtitle: 'CA, bénéfice, top produits et recouvrement',
                keywords: const ['rapport', 'chiffre affaires', 'bilan'],
                isLocked: !reportsGranted,
                lockedBadgeText: 'PRO',
                onTap: () => _openModuleIfAuthorized(
                  context,
                  module: ArikeModule.reports,
                  moduleTitle: 'Statistiques & Analyses',
                  onNavigate: () =>
                      _pushPage(context, ReportsPage(session: activeSession)),
                ),
              ),
            if (_canViewReports)
              _MoreModuleItem(
                id: 'sales_analysis',
                icon: Icons.analytics_outlined,
                title: 'Analyse des ventes',
                subtitle: 'Prix pratiqués, produits vendus et écarts',
                keywords: const ['tendances', 'marges', 'remises'],
                isLocked: !reportsGranted,
                lockedBadgeText: 'PRO',
                onTap: () => _openModuleIfAuthorized(
                  context,
                  module: ArikeModule.reports,
                  moduleTitle: 'Analyse des Ventes',
                  onNavigate: () => _pushPage(
                    context,
                    SalesAnalysisPage(session: activeSession),
                  ),
                ),
              ),
            _MoreModuleItem(
              id: 'stock_valuation',
              icon: Icons.account_balance_wallet_outlined,
              title: 'Valorisation du Stock',
              subtitle: 'Capital immobilisé, CA potentiel, marge et stock dormant',
              keywords: const ['inventaire', 'pmp', 'valeur'],
              onTap: () =>
                  _pushPage(context, StockAnalysisPage(session: activeSession)),
            ),
            if (_canViewExpenses)
              _MoreModuleItem(
                id: 'expenses',
                icon: Icons.payments_outlined,
                title: 'Dépenses',
                subtitle: 'Charges, caisse et bénéfice réel',
                keywords: const ['frais', 'facture', 'charge'],
                isLocked: !expensesGranted,
                lockedBadgeText: 'ESSENTIEL',
                onTap: () => _openModuleIfAuthorized(
                  context,
                  module: ArikeModule.expenses,
                  moduleTitle: 'Dépenses & Charges',
                  onNavigate: () =>
                      _pushPage(context, ExpensesPage(session: activeSession)),
                ),
              ),
            if (_canViewProcurement)
              _MoreModuleItem(
                id: 'procurement',
                icon: Icons.local_shipping_outlined,
                title: 'Approvisionnement',
                subtitle: 'Commandes fournisseurs, réceptions et stocks',
                keywords: const ['achat', 'fournisseur', 'réception'],
                isLocked: !procurementGranted,
                lockedBadgeText: 'ESSENTIEL',
                onTap: () => _openModuleIfAuthorized(
                  context,
                  module: ArikeModule.purchases,
                  moduleTitle: 'Approvisionnement & Commandes',
                  onNavigate: () => _pushPage(
                    context,
                    ProcurementPage(session: activeSession),
                  ),
                ),
              ),
            if (_canViewSalesOrders)
              _MoreModuleItem(
                id: 'sales_orders',
                icon: Icons.assignment_outlined,
                title: 'Commandes clients',
                subtitle: 'Commandes, livraisons partielles et refus',
                keywords: const ['livraison', 'bon de commande'],
                isLocked: !salesOrdersGranted,
                lockedBadgeText: salesOrdersGranted ? null : 'ESSENTIEL',
                onTap: () => _openModuleIfAuthorized(
                  context,
                  module: ArikeModule.salesOrders,
                  moduleTitle: 'Commandes Clients',
                  onNavigate: () => _pushPage(
                    context,
                    SalesOrdersPage(session: activeSession),
                  ),
                ),
              ),
            if (_canViewStockTransfer)
              _MoreModuleItem(
                id: 'stock_transfer',
                icon: Icons.swap_horiz_outlined,
                title: 'Transferts inter-boutiques',
                subtitle: 'Envoyer ou recevoir du stock entre vos boutiques',
                keywords: const ['qr', 'envoi', 'réception'],
                isLocked: !multiShopGranted,
                lockedBadgeText: 'PRO',
                onTap: () => _openModuleIfAuthorized(
                  context,
                  module: ArikeModule.multiShop,
                  moduleTitle: 'Transferts Inter-boutiques',
                  onNavigate: () =>
                      _pushPage(context, const StockTransferPage()),
                ),
              ),
          ],
        ),
      if (_canViewCashSessions ||
          _canUseCalculators ||
          _canViewFxExchange ||
          _canViewDebts)
        _MoreSection(
          title: 'Finance & Outils',
          icon: Icons.account_balance_wallet_outlined,
          items: [
            if (_canViewCashSessions)
              _MoreModuleItem(
                id: 'cash_sessions',
                icon: Icons.point_of_sale_outlined,
                title: 'Gestion de caisse',
                subtitle: 'Ouverture, suivi et clôture de caisse',
                keywords: const ['tiroir', 'session', 'clôture', 'remise'],
                onTap: () => _pushPage(
                  context,
                  CashSessionsPage(session: activeSession),
                ),
              ),
            if (_canViewFxExchange &&
                !sl<FxWorkspaceModeController>().useFxPrimaryShell)
              _MoreModuleItem(
                id: 'fx_exchange',
                icon: Icons.currency_exchange,
                title: 'Bureau de change',
                subtitle: 'Opérations multi-devises, taux et caisses FX',
                keywords: const ['devises', 'euro', 'dollar', 'naira', 'change'],
                isLocked: !fxGranted,
                lockedBadgeText: 'PRO',
                onTap: () => _openModuleIfAuthorized(
                  context,
                  module: ArikeModule.fxExchange,
                  moduleTitle: 'Bureau de Change FX',
                  onNavigate: () => _pushPage(
                    context,
                    FxExchangePage(session: activeSession),
                  ),
                ),
              ),
            if (_canUseCalculators)
              _MoreModuleItem(
                id: 'calculators',
                icon: Icons.calculate_outlined,
                title: 'Calculateurs métiers',
                subtitle: 'Calculateur de carrelage, peinture, béton, etc.',
                keywords: const ['devis', 'surface', 'carreau', 'peinture'],
                onTap: () => _pushPage(
                  context,
                  CalculatorsPage(session: activeSession),
                ),
              ),
            if (_canViewDebts)
              _MoreModuleItem(
                id: 'forgiven_debts',
                icon: Icons.volunteer_activism_outlined,
                title: 'Dettes pardonnées',
                subtitle: 'Motif, date et montant annulé',
                keywords: const ['créance', 'remise dette', 'client'],
                onTap: () => _pushPage(
                  context,
                  ForgivenDebtsPage(session: activeSession),
                ),
              ),
          ],
        ),
      _MoreSection(
        title: 'Administration & Assistance',
        icon: Icons.settings_outlined,
        items: [
          _MoreModuleItem(
            id: 'help',
            icon: Icons.menu_book_outlined,
            title: 'Aide & guides',
            subtitle: 'Guides pas à pas pour chaque action de chaque module',
            keywords: const ['tutoriel', 'support', 'documentation'],
            onTap: () => _pushPage(context, const HelpHubPage()),
          ),
          if (_canManageSettings)
            _MoreModuleItem(
              id: 'settings',
              icon: Icons.tune_outlined,
              title: 'Paramètres',
              subtitle: 'Boutique, sécurité, reçus et sauvegarde',
              keywords: const ['imprimante', 'thème', 'pin', 'sauvegarde'],
              onTap: () =>
                  _pushPage(context, SettingsPage(session: activeSession)),
            ),
          if (_canManageSync)
            _MoreModuleItem(
              id: 'sync_conflicts',
              icon: Icons.sync_problem_outlined,
              title: 'Conflits de synchronisation',
              subtitle: 'Résoudre les différences local / cloud',
              keywords: const ['réseau', 'offline', 'fusion'],
              onTap: () =>
                  _pushPage(context, SyncConflictsPage(session: activeSession)),
            ),
          if (_canManageAlerts)
            _MoreModuleItem(
              id: 'notifications',
              icon: Icons.notifications_outlined,
              title: 'Alertes',
              subtitle: 'Stock, dettes, résumé du jour et sauvegarde',
              keywords: const ['rappels', 'notifications'],
              onTap: () => _pushPage(
                context,
                NotificationSettingsPage(session: activeSession),
              ),
            ),
          if (_canViewAudit)
            _MoreModuleItem(
              id: 'audit',
              icon: Icons.history_outlined,
              title: 'Journal d\'audit',
              subtitle: 'Actions sensibles — patron uniquement',
              keywords: const ['historique', 'traçabilité', 'logs'],
              onTap: () =>
                  _pushPage(context, AuditJournalPage(session: activeSession)),
            ),
          if (ProductionMessagePolicy.showServerConfiguration)
            _MoreModuleItem(
              id: 'api_settings',
              icon: Icons.cloud_outlined,
              title: 'Connexion cloud (dev)',
              subtitle: 'Configuration avancée du service en ligne',
              keywords: const ['serveur', 'api', 'url'],
              onTap: () => _pushPage(context, const ApiSettingsPage()),
            ),
        ],
      ),
      _MoreSection(
        title: 'Session & Compte',
        icon: Icons.lock_person_outlined,
        items: [
          _MoreModuleItem(
            id: 'lock',
            icon: Icons.lock_outline_rounded,
            title: 'Verrouiller',
            subtitle: 'Retour à l\'écran PIN (session conservée)',
            keywords: const ['pin', 'code', 'sécurité'],
            onTap: () =>
                context.read<AuthBloc>().add(const AuthAppLockedRequested()),
          ),
          _MoreModuleItem(
            id: 'logout',
            icon: Icons.logout_rounded,
            title: 'Déconnexion',
            subtitle: 'Quitter cette identité — reconnexion WhatsApp',
            keywords: const ['quitter', 'compte'],
            destructive: true,
            onTap: () => _confirmLogout(context, activeSession),
          ),
        ],
      ),
    ];
  }

  Future<void> _confirmChangeIdentity(BuildContext context) async {
    final confirmed = await showAdaptiveConfirm(
      context: context,
      title: 'Changer d\'identité',
      message: 'Vous allez quitter l\'identité courante.\n\n'
          'Reconnectez-vous via WhatsApp pour choisir une autre entreprise '
          'ou un autre rôle.',
      confirmLabel: 'Continuer',
      cancelLabel: 'Annuler',
      icon: Icons.switch_account_outlined,
    );

    if (confirmed && context.mounted) {
      context.read<AuthBloc>().add(const AuthLogoutRequested());
    }
  }

  Future<void> _confirmLogout(BuildContext context, AuthSession session) async {
    final confirmed = await showAdaptiveConfirm(
      context: context,
      title: 'Déconnexion',
      message: 'Quitter l\'identité « ${session.user.name} » sur '
          '« ${session.shop.name} » ?\n\n'
          'Votre session sera fermée. Reconnectez-vous via WhatsApp pour '
          'accéder à nouveau à votre identité.',
      confirmLabel: 'Déconnexion',
      cancelLabel: 'Annuler',
      icon: Icons.logout_rounded,
      destructive: true,
    );

    if (confirmed && context.mounted) {
      context.read<AuthBloc>().add(const AuthLogoutRequested());
    }
  }
}

class _MoreSection {
  const _MoreSection({
    required this.title,
    required this.icon,
    required this.items,
  });

  final String title;
  final IconData icon;
  final List<_MoreModuleItem> items;
}

class _MoreModuleItem {
  const _MoreModuleItem({
    required this.id,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.keywords = const [],
    this.isLocked = false,
    this.lockedBadgeText,
    this.destructive = false,
  });

  final String id;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final List<String> keywords;
  final bool isLocked;
  final String? lockedBadgeText;
  final bool destructive;
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.icon,
  });

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(
        top: AppSpacing.md,
        bottom: AppSpacing.xs,
        left: 4,
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: colorScheme.primary),
          const SizedBox(width: AppSpacing.xs),
          Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: colorScheme.primary,
                ),
          ),
        ],
      ),
    );
  }
}
