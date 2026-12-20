import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/theme_mode_controller.dart';
import '../../core/theme/ui_scale_controller.dart';

import '../../features/subscription/domain/services/subscription_controller.dart';
import '../../features/subscription/data/services/fedapay_remote_service.dart';
import '../../features/subscription/data/services/subscription_remote_service.dart';

import '../../core/audit/local_audit_writer.dart';
import '../../core/backup/google_drive_backup_service.dart';
import '../../core/backup/shop_backup_service.dart';
import '../../core/updates/app_update_service.dart';
import '../../core/maintenance/product_dedupe_service.dart';
import '../../core/database/app_database.dart' hide Supplier, PurchaseOrder, PurchaseOrderItem, PurchaseReceipt, PurchaseReceiptItem, SupplierInvoice, SupplierPayment;
import '../../features/procurement/data/datasources/procurement_local_datasource.dart';
import '../../features/procurement/data/datasources/procurement_remote_datasource.dart';
import '../../features/procurement/data/repositories/procurement_repository_impl.dart';
import '../../features/procurement/data/services/procurement_sync_status_service.dart';
import '../../features/procurement/domain/repositories/procurement_repository.dart';
import '../../features/procurement/presentation/bloc/procurement_bloc.dart';
import '../../features/stock_transfer/data/datasources/stock_transfer_local_datasource.dart';
import '../../features/stock_transfer/data/datasources/stock_transfer_remote_datasource.dart';
import '../../features/stock_transfer/data/repositories/stock_transfer_repository_impl.dart';
import '../../features/stock_transfer/domain/repositories/stock_transfer_repository.dart';
import '../../features/sales_orders/data/datasources/sales_order_local_datasource.dart';
import '../../features/sales_orders/data/datasources/sales_order_remote_datasource.dart';
import '../../features/sales_orders/data/repositories/sales_order_repository_impl.dart';
import '../../features/sales_orders/domain/repositories/sales_order_repository.dart';
import '../../features/fx_exchange/data/datasources/local/fx_exchange_local_datasource.dart';
import '../../features/fx_exchange/data/datasources/remote/fx_exchange_remote_datasource.dart';
import '../../features/fx_exchange/data/repositories/fx_exchange_repository_impl.dart';
import '../../features/fx_exchange/domain/repositories/fx_exchange_repository.dart';
import '../../features/fx_exchange/domain/usecases/fx_exchange_usecases.dart';
import '../../features/fx_exchange/presentation/fx_workspace_mode_controller.dart';
import '../../core/security/device_identity_service.dart';
import '../../core/auth/app_lock_controller.dart';
import '../../core/auth/cloud_session_coordinator.dart';
import '../../core/auth/cloud_session_controller.dart';
import '../../core/auth/cloud_session_repair_service.dart';
import '../../core/auth/recent_pin_proof.dart';
import '../../core/network/online_session_policy.dart';
import '../../core/network/remote_api_runner.dart';
import '../../core/network/remote_api_guard.dart';
import '../../core/network/active_shop_context.dart';
import '../../core/network/api_client.dart';
import '../../core/network/network_info.dart';
import '../../core/network/network_monitor.dart';
import '../../core/security/lockout_policy.dart';
import '../../core/security/pin_hasher.dart';
import '../../core/security/recovery_token_service.dart';
import '../../core/storage/api_settings_storage.dart';
import '../../core/storage/auth_credentials_storage.dart';
import '../../core/storage/auth_flow_storage.dart';
import '../../core/storage/database_key_storage.dart';
import '../../core/storage/device_id_storage.dart';
import '../../core/storage/form_draft_storage.dart';
import '../../core/storage/last_shop_storage.dart';
import '../../core/storage/onboarding_storage.dart';
import '../../core/storage/safe_secure_storage.dart';
import '../../core/storage/session_storage.dart';
import '../../features/auth/data/datasources/local/biometric_local_datasource.dart';
import '../../features/auth/data/datasources/remote/auth_remote_datasource.dart';
import '../../features/auth/data/repositories/auth_repository_impl.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/auth/domain/usecases/auth_usecases.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../core/sync/cloud_sync_enabler.dart';
import '../../core/sync/cloud_sync_preferences.dart';
import '../../core/sync/local_write_sync_recorder.dart';
import '../../core/sync/sync_adapters.dart';
import '../../core/sync/sync_policy.dart';
import '../../core/sync/sync_conflict_service.dart';
import '../../core/sync/sync_queue_datasource.dart';
import '../../core/sync/sync_queue_processor.dart';
import '../../core/sync/sync_service.dart';
import '../../core/sync/sync_snapshot.dart';
import '../../features/calculators/data/datasources/local/calculators_local_datasource.dart';
import '../../features/calculators/data/datasources/remote/calculators_remote_datasource.dart';
import '../../features/calculators/data/repositories/calculators_repository_impl.dart';
import '../../features/calculators/domain/repositories/calculators_repository.dart';
import '../../features/calculators/presentation/bloc/calculators_bloc.dart';
import '../../features/dashboard/data/datasources/local/dashboard_local_datasource.dart';
import '../../features/dashboard/data/repositories/dashboard_repository_impl.dart';
import '../../features/dashboard/domain/repositories/dashboard_repository.dart';
import '../../features/dashboard/domain/services/dashboard_aggregation_service.dart';
import '../../features/dashboard/domain/usecases/get_dashboard.dart';
import '../../features/inventory/data/datasources/local/inventory_local_datasource.dart';
import '../../features/inventory/data/datasources/local/product_pricing_local_datasource.dart';
import '../../features/inventory/domain/services/product_pricing_service.dart';
import '../../features/inventory/data/datasources/remote/inventory_remote_datasource.dart';
import '../../features/inventory/data/repositories/inventory_repository_impl.dart';
import '../../features/inventory/domain/repositories/inventory_repository.dart';
import '../../features/inventory/domain/services/category_validation_service.dart';
import '../../features/inventory/domain/services/product_validation_service.dart';
import '../../features/inventory/domain/services/stock_valuation_service.dart';
import '../../features/inventory/domain/usecases/inventory_usecases.dart';
import '../../features/inventory/domain/usecases/stock_valuation_usecases.dart';
import '../../features/inventory/data/datasources/local/inventory_lot_local_datasource.dart';
import '../../features/inventory/data/datasources/local/stock_valuation_local_datasource.dart';
import '../../features/shop/data/datasources/remote/shop_remote_datasource.dart';
import '../../features/shop/data/repositories/shop_repository_impl.dart';
import '../../features/shop/domain/repositories/shop_repository.dart';
import '../../features/shop/domain/usecases/shop_usecases.dart';
import '../../features/users/data/datasources/remote/user_remote_datasource.dart';
import '../../features/users/data/repositories/user_repository_impl.dart';
import '../../features/users/domain/repositories/user_repository.dart';
import '../../features/users/domain/usecases/user_usecases.dart';
import '../../features/rbac/data/datasources/remote/rbac_remote_datasource.dart';
import '../../features/rbac/data/repositories/rbac_repository_impl.dart';
import '../../features/rbac/domain/repositories/rbac_repository.dart';
import '../../features/rbac/domain/usecases/rbac_usecases.dart';
import '../../features/rbac/domain/usecases/refresh_session_permissions.dart';
import '../../features/customers/data/datasources/local/customers_local_datasource.dart';
import '../../features/customers/data/datasources/remote/customers_remote_datasource.dart';
import '../../features/customers/data/repositories/customer_repository_impl.dart';
import '../../features/customers/domain/repositories/customer_repository.dart';
import '../../features/customers/domain/services/customer_validation_service.dart';
import '../../features/customers/domain/usecases/customer_usecases.dart';
import '../../features/debts/data/datasources/local/debts_local_datasource.dart';
import '../../features/debts/data/datasources/remote/debts_remote_datasource.dart';
import '../../features/debts/data/repositories/debt_repository_impl.dart';
import '../../features/debts/domain/repositories/debt_repository.dart';
import '../../features/debts/domain/services/debt_validation_service.dart';
import '../../features/debts/domain/usecases/debt_usecases.dart';
import '../../features/reports/data/datasources/local/reports_local_datasource.dart';
import '../../features/reports/data/datasources/remote/reports_remote_datasource.dart';
import '../../features/reports/data/repositories/report_repository_impl.dart';
import '../../features/reports/domain/repositories/report_repository.dart';
import '../../features/reports/domain/services/report_aggregation_service.dart';
import '../../features/reports/domain/usecases/get_report.dart';
import '../../features/reports/presentation/services/report_pdf_exporter.dart';
import '../../features/sales_analysis/data/datasources/local/sales_analysis_local_datasource.dart';
import '../../features/sales_analysis/data/datasources/remote/sales_analysis_remote_datasource.dart';
import '../../features/sales_analysis/data/repositories/sales_analysis_repository_impl.dart';
import '../../features/sales_analysis/domain/repositories/sales_analysis_repository.dart';
import '../../features/sales_analysis/domain/usecases/sales_analysis_usecases.dart';
import '../../features/expenses/data/datasources/local/expenses_local_datasource.dart';
import '../../features/expenses/data/datasources/remote/expenses_remote_datasource.dart';
import '../../features/expenses/data/repositories/expense_repository_impl.dart';
import '../../features/expenses/domain/repositories/expense_repository.dart';
import '../../features/expenses/domain/usecases/expense_usecases.dart';
import '../../features/expenses/presentation/services/expense_pdf_exporter.dart';
import '../../features/cash_sessions/data/datasources/local/cash_sessions_local_datasource.dart';
import '../../features/cash_sessions/data/datasources/remote/cash_sessions_remote_datasource.dart';
import '../../features/cash_sessions/data/repositories/cash_session_repository_impl.dart';
import '../../features/cash_sessions/domain/repositories/cash_session_repository.dart';
import '../../features/cash_sessions/domain/usecases/cash_session_usecases.dart';
import '../../features/cash_sessions/presentation/services/cash_session_pdf_exporter.dart';
import '../../features/notifications/data/datasources/local/notifications_local_datasource.dart';
import '../../features/notifications/data/datasources/remote/notifications_remote_datasource.dart';
import '../../features/notifications/data/repositories/notification_repository_impl.dart';
import '../../features/notifications/domain/repositories/notification_repository.dart';
import '../../features/notifications/domain/services/notification_feed_builder.dart';
import '../../features/notifications/domain/usecases/notification_usecases.dart';
import '../../core/notifications/local_notification_service.dart';
import '../../core/notifications/notification_deep_link_handler.dart';
import '../../core/notifications/notification_orchestrator.dart';
import '../../features/settings/data/datasources/local/settings_local_datasource.dart';
import '../../features/settings/data/datasources/remote/settings_remote_datasource.dart';
import '../../features/settings/data/repositories/settings_repository_impl.dart';
import '../../features/settings/domain/repositories/settings_repository.dart';
import '../../features/settings/domain/services/settings_validation_service.dart';
import '../../features/settings/domain/usecases/settings_usecases.dart';
import '../../features/audit/data/datasources/local/audit_local_datasource.dart';
import '../../features/audit/data/datasources/remote/audit_remote_datasource.dart';
import '../../features/audit/data/mappers/audit_mapper.dart';
import '../../features/audit/data/repositories/audit_repository_impl.dart';
import '../../features/audit/domain/repositories/audit_repository.dart';
import '../../features/audit/domain/services/audit_label_service.dart';
import '../../features/audit/domain/usecases/audit_usecases.dart';
import '../../features/audit/presentation/services/audit_pdf_exporter.dart';
import '../../features/sales/data/datasources/local/sales_local_datasource.dart';
import '../../features/sales/data/datasources/local/customer_product_price_local_datasource.dart';
import '../../features/sales/data/datasources/remote/sales_remote_datasource.dart';
import '../../features/sales/data/repositories/sale_repository_impl.dart';
import '../../features/sales/domain/repositories/sale_repository.dart';
import '../../features/sales/domain/services/receipt_formatter_service.dart';
import '../../features/sales/domain/services/receipt_number_service.dart';
import '../../features/sales/domain/services/sale_validation_service.dart';
import '../../features/sales/domain/usecases/sale_usecases.dart';
import '../../features/voice_input/data/speech_recognition_service.dart';
import '../../features/voice_input/data/voice_input_preferences.dart';
import '../../features/voice_input/domain/services/entity_matcher.dart';
import '../../features/voice_input/domain/services/voice_intent_parser.dart';
import '../../features/voice_input/domain/services/voice_intent_router.dart';
import '../../features/voice_input/presentation/cubit/voice_input_cubit.dart';
import 'package:get_it/get_it.dart';
import 'package:local_auth/local_auth.dart';

final sl = GetIt.instance;

/// Enregistre le module Statistiques si absent (hot reload après ajout DI).
void ensureReportsDependencies() {
  if (sl.isRegistered<GetReport>()) return;

  ensureExpensesDependencies();

  if (!sl.isRegistered<ReportAggregationService>()) {
    sl.registerLazySingleton(() => const ReportAggregationService());
  }
  if (!sl.isRegistered<ReportsLocalDatasource>()) {
    sl.registerLazySingleton(() => ReportsLocalDatasource(sl()));
  }
  if (!sl.isRegistered<ReportsRemoteDatasource>()) {
    sl.registerLazySingleton(() => ReportsRemoteDatasource(sl()));
  }
  if (!sl.isRegistered<ReportRepository>()) {
    sl.registerLazySingleton<ReportRepository>(
      () => ReportRepositoryImpl(
        local: sl(),
        remote: sl(),
        apiGuard: sl(),
        expensesLocal: sl<ExpensesLocalDatasource>(),
        aggregation: sl(),
      ),
    );
  }
  sl.registerLazySingleton<GetReport>(
    () => GetReport(sl<ReportRepository>()),
  );
  sl.registerLazySingleton(() => const ReportPdfExporter());
}

/// Enregistre le module Analyse des ventes si absent.
void ensureSalesAnalysisDependencies() {
  if (!sl.isRegistered<SalesAnalysisLocalDatasource>()) {
    sl.registerLazySingleton(() => SalesAnalysisLocalDatasource(sl()));
  }
  if (!sl.isRegistered<SalesAnalysisRemoteDatasource>()) {
    sl.registerLazySingleton(() => SalesAnalysisRemoteDatasource(sl()));
  }
  if (!sl.isRegistered<SalesAnalysisRepository>()) {
    sl.registerLazySingleton<SalesAnalysisRepository>(
      () => SalesAnalysisRepositoryImpl(
        local: sl(),
        remote: sl(),
        apiGuard: sl(),
      ),
    );
  }
  if (!sl.isRegistered<ListProductSalesAnalysis>()) {
    sl.registerLazySingleton(
      () => ListProductSalesAnalysis(sl<SalesAnalysisRepository>()),
    );
  }
  if (!sl.isRegistered<ListProductSummariesByCategory>()) {
    sl.registerLazySingleton(
      () => ListProductSummariesByCategory(sl<SalesAnalysisRepository>()),
    );
  }
  if (!sl.isRegistered<GetProductSalesDetail>()) {
    sl.registerLazySingleton(
      () => GetProductSalesDetail(sl<SalesAnalysisRepository>()),
    );
  }
  if (!sl.isRegistered<ListEmployeePriceAnalysis>()) {
    sl.registerLazySingleton(
      () => ListEmployeePriceAnalysis(sl<SalesAnalysisRepository>()),
    );
  }
  if (!sl.isRegistered<ListCustomerSalesInsights>()) {
    sl.registerLazySingleton(
      () => ListCustomerSalesInsights(sl<SalesAnalysisRepository>()),
    );
  }
  if (!sl.isRegistered<GetCustomerPriceHabits>()) {
    sl.registerLazySingleton(
      () => GetCustomerPriceHabits(sl<SalesAnalysisRepository>()),
    );
  }
  if (!sl.isRegistered<GetProductSoldPriceRange>()) {
    sl.registerLazySingleton(
      () => GetProductSoldPriceRange(sl<SalesAnalysisRepository>()),
    );
  }
  if (!sl.isRegistered<ListCategorySalesAnalysis>()) {
    sl.registerLazySingleton(
      () => ListCategorySalesAnalysis(sl<SalesAnalysisRepository>()),
    );
  }
  if (!sl.isRegistered<GetMarginAnalysis>()) {
    sl.registerLazySingleton(
      () => GetMarginAnalysis(sl<SalesAnalysisRepository>()),
    );
  }
  if (!sl.isRegistered<ListPriceDeviationAnalysis>()) {
    sl.registerLazySingleton(
      () => ListPriceDeviationAnalysis(sl<SalesAnalysisRepository>()),
    );
  }
  if (!sl.isRegistered<GetSalesTrendAnalysis>()) {
    sl.registerLazySingleton(
      () => GetSalesTrendAnalysis(sl<SalesAnalysisRepository>()),
    );
  }
  if (!sl.isRegistered<ClearSalesAnalysisRemoteCache>()) {
    sl.registerLazySingleton(
      () => ClearSalesAnalysisRemoteCache(sl<SalesAnalysisRepository>()),
    );
  }
}

/// Enregistre le contrôleur de mise à l'échelle des polices (Text Scaling).
void ensureUiScaleDependencies() {
  if (!sl.isRegistered<UiScaleController>()) {
    sl.registerLazySingleton(
      () => UiScaleController(sl<SharedPreferences>()),
    );
  }
}

/// Enregistre le contrôleur de mode d'apparence (Clair, Sombre, Système).
void ensureThemeModeDependencies() {
  if (!sl.isRegistered<ThemeModeController>()) {
    sl.registerLazySingleton(
      () => ThemeModeController(sl<SharedPreferences>()),
    );
  }
}

/// Enregistre le module saisie vocale si absent.
void ensureVoiceInputDependencies() {
  if (!sl.isRegistered<VoiceInputPreferences>()) {
    sl.registerLazySingleton(
      () => VoiceInputPreferences(sl<SharedPreferences>()),
    );
  }
  if (!sl.isRegistered<SpeechRecognitionService>()) {
    sl.registerLazySingleton(SpeechRecognitionService.new);
  }
  if (!sl.isRegistered<EntityMatcher>()) {
    sl.registerLazySingleton(() => const EntityMatcher());
  }
  if (!sl.isRegistered<VoiceIntentParser>()) {
    sl.registerLazySingleton(
      () => VoiceIntentParser(
        matcher: sl<EntityMatcher>(),
        router: const VoiceIntentRouter(),
      ),
    );
  }
  if (!sl.isRegistered<VoiceInputCubit>()) {
    sl.registerFactory(
      () => VoiceInputCubit(
        speech: sl(),
        parser: sl(),
        preferences: sl(),
      ),
    );
  }
}

/// Enregistre le module Dépenses si absent.
void ensureExpensesDependencies() {
  if (sl.isRegistered<ExpensesLocalDatasource>()) return;

  if (!sl.isRegistered<ExpensesLocalDatasource>()) {
    sl.registerLazySingleton(() => ExpensesLocalDatasource(sl()));
  }
  if (!sl.isRegistered<ExpensesRemoteDatasource>()) {
    sl.registerLazySingleton(() => ExpensesRemoteDatasource(sl()));
  }
  if (!sl.isRegistered<ExpenseRepository>()) {
    sl.registerLazySingleton<ExpenseRepository>(
      () => ExpenseRepositoryImpl(
        local: sl(),
        remote: sl(),
        apiGuard: sl(),
        syncPolicy: sl(),
        recorder: sl(),
      ),
    );
  }
  if (!sl.isRegistered<ListExpenses>()) {
    sl.registerLazySingleton(() => ListExpenses(sl()));
  }
  if (!sl.isRegistered<CreateExpense>()) {
    sl.registerLazySingleton(() => CreateExpense(sl()));
  }
  if (!sl.isRegistered<UpdateExpense>()) {
    sl.registerLazySingleton(() => UpdateExpense(sl()));
  }
  if (!sl.isRegistered<DeleteExpense>()) {
    sl.registerLazySingleton(() => DeleteExpense(sl()));
  }
  if (!sl.isRegistered<GetExpenseSummary>()) {
    sl.registerLazySingleton(() => GetExpenseSummary(sl()));
  }
  if (!sl.isRegistered<ListExpenseCategories>()) {
    sl.registerLazySingleton(() => ListExpenseCategories(sl()));
  }
  if (!sl.isRegistered<CreateExpenseCategory>()) {
    sl.registerLazySingleton(() => CreateExpenseCategory(sl()));
  }
  if (!sl.isRegistered<GetExpensesByCategory>()) {
    sl.registerLazySingleton(() => GetExpensesByCategory(sl()));
  }
  if (!sl.isRegistered<SumValidatedExpenses>()) {
    sl.registerLazySingleton(() => SumValidatedExpenses(sl()));
  }
  if (!sl.isRegistered<GetExpenseDetail>()) {
    sl.registerLazySingleton(() => GetExpenseDetail(sl()));
  }
  if (!sl.isRegistered<UpsertCategoryBudget>()) {
    sl.registerLazySingleton(() => UpsertCategoryBudget(sl()));
  }
  if (!sl.isRegistered<GenerateRecurringExpenses>()) {
    sl.registerLazySingleton(() => GenerateRecurringExpenses(sl()));
  }
  if (!sl.isRegistered<SyncExpensesFromRemote>()) {
    sl.registerLazySingleton(() => SyncExpensesFromRemote(sl()));
  }
  if (!sl.isRegistered<ExpensePdfExporter>()) {
    sl.registerLazySingleton(() => const ExpensePdfExporter());
  }
}

/// Enregistre le module Approvisionnement si absent.
void ensureProcurementDependencies() {
  if (!sl.isRegistered<ProcurementLocalDatasource>()) {
    sl.registerLazySingleton(() => ProcurementLocalDatasource(sl()));
  }
  if (!sl.isRegistered<ProcurementRemoteDatasource>()) {
    sl.registerLazySingleton(() => ProcurementRemoteDatasource(sl()));
  }
  if (!sl.isRegistered<ProcurementSyncStatusService>()) {
    sl.registerLazySingleton(
      () => ProcurementSyncStatusService(queue: sl(), local: sl()),
    );
  }
  if (!sl.isRegistered<ProcurementRepository>()) {
    sl.registerLazySingleton<ProcurementRepository>(
      () => ProcurementRepositoryImpl(
        local: sl(),
        remote: sl(),
        apiGuard: sl(),
        syncPolicy: sl(),
        recorder: sl(),
        syncStatus: sl(),
      ),
    );
  }
  if (!sl.isRegistered<ProcurementBloc>()) {
    sl.registerFactory(() => ProcurementBloc(repository: sl(), session: sl()));
  }
}

/// Enregistre le module Transferts inter-boutiques si absent.
void ensureStockTransferDependencies() {
  if (!sl.isRegistered<StockTransferLocalDatasource>()) {
    sl.registerLazySingleton(() => StockTransferLocalDatasource(sl()));
  }
  if (!sl.isRegistered<StockTransferRemoteDatasource>()) {
    sl.registerLazySingleton(() => StockTransferRemoteDatasource(sl()));
  }
  if (!sl.isRegistered<StockTransferRepository>()) {
    sl.registerLazySingleton<StockTransferRepository>(
      () => StockTransferRepositoryImpl(
        local: sl(),
        remote: sl(),
        apiGuard: sl(),
        syncPolicy: sl(),
        shopRepository: sl(),
        recorder: sl(),
      ),
    );
  }
}

/// Enregistre le module Commandes clients si absent.
void ensureSalesOrderDependencies() {
  if (!sl.isRegistered<SalesOrderLocalDatasource>()) {
    sl.registerLazySingleton(
      () => SalesOrderLocalDatasource(sl(), deviceIds: sl()),
    );
  }
  if (!sl.isRegistered<SalesOrderRemoteDatasource>()) {
    sl.registerLazySingleton(() => SalesOrderRemoteDatasource(sl()));
  }
  if (!sl.isRegistered<SalesOrderRepository>()) {
    sl.registerLazySingleton<SalesOrderRepository>(
      () => SalesOrderRepositoryImpl(
        local: sl(),
        remote: sl(),
        apiGuard: sl(),
        syncPolicy: sl(),
        recorder: sl(),
        notificationOrchestrator: sl.isRegistered<NotificationOrchestrator>()
            ? sl<NotificationOrchestrator>()
            : null,
      ),
    );
  }
}

/// Enregistre le module Gestion de caisse si absent.
void ensureCashSessionDependencies() {
  if (!sl.isRegistered<CashSessionsLocalDatasource>()) {
    sl.registerLazySingleton(() => CashSessionsLocalDatasource(sl()));
  }
  if (!sl.isRegistered<CashSessionsRemoteDatasource>()) {
    sl.registerLazySingleton(() => CashSessionsRemoteDatasource(sl()));
  }
  if (!sl.isRegistered<CashSessionRepository>()) {
    sl.registerLazySingleton<CashSessionRepository>(
      () => CashSessionRepositoryImpl(
        local: sl(),
        remote: sl(),
        apiGuard: sl(),
        recorder: sl(),
      ),
    );
  }
  if (!sl.isRegistered<FindOpenCashSession>()) {
    sl.registerLazySingleton(() => FindOpenCashSession(sl()));
  }
  if (!sl.isRegistered<ListCashSessions>()) {
    sl.registerLazySingleton(() => ListCashSessions(sl()));
  }
  if (!sl.isRegistered<GetCashSession>()) {
    sl.registerLazySingleton(() => GetCashSession(sl()));
  }
  if (!sl.isRegistered<GetCashSessionLiveTotals>()) {
    sl.registerLazySingleton(() => GetCashSessionLiveTotals(sl()));
  }
  if (!sl.isRegistered<ListCashMovements>()) {
    sl.registerLazySingleton(() => ListCashMovements(sl()));
  }
  if (!sl.isRegistered<OpenCashSession>()) {
    sl.registerLazySingleton(() => OpenCashSession(sl()));
  }
  if (!sl.isRegistered<CloseCashSession>()) {
    sl.registerLazySingleton(() => CloseCashSession(sl(), sl()));
  }
  if (!sl.isRegistered<SubmitCashSessionClosing>()) {
    sl.registerLazySingleton(() => SubmitCashSessionClosing(sl()));
  }
  if (!sl.isRegistered<ApproveCashSession>()) {
    sl.registerLazySingleton(() => ApproveCashSession(sl()));
  }
  if (!sl.isRegistered<RecordOwnerDrop>()) {
    sl.registerLazySingleton(() => RecordOwnerDrop(sl()));
  }
  if (!sl.isRegistered<RecordCashMovement>()) {
    sl.registerLazySingleton(() => RecordCashMovement(sl()));
  }
  if (!sl.isRegistered<SyncCashSessionsFromRemote>()) {
    sl.registerLazySingleton(() => SyncCashSessionsFromRemote(sl()));
  }
  if (!sl.isRegistered<GetCashSessionSoldProducts>()) {
    sl.registerLazySingleton(() => GetCashSessionSoldProducts(sl()));
  }
  if (!sl.isRegistered<CashSessionsRemoteSyncAdapter>()) {
    sl.registerLazySingleton(
      () => CashSessionsRemoteSyncAdapter(sl<CashSessionRepository>()),
    );
  }
  if (!sl.isRegistered<CashSessionPdfExporter>()) {
    sl.registerLazySingleton(() => const CashSessionPdfExporter());
  }
}

/// Enregistre le module Bureau de change si absent.
void ensureFxExchangeDependencies() {
  if (!sl.isRegistered<FxExchangeLocalDatasource>()) {
    sl.registerLazySingleton(() => FxExchangeLocalDatasource(sl()));
  }
  if (!sl.isRegistered<FxExchangeRemoteDatasource>()) {
    sl.registerLazySingleton(() => FxExchangeRemoteDatasource(sl()));
  }
  if (!sl.isRegistered<FxExchangeRepository>()) {
    sl.registerLazySingleton<FxExchangeRepository>(
      () => FxExchangeRepositoryImpl(
        local: sl(),
        remote: sl(),
        apiGuard: sl(),
        recorder: sl(),
        syncPolicy: sl(),
      ),
    );
  }
  if (!sl.isRegistered<IsFxModuleEnabled>()) {
    sl.registerLazySingleton(() => IsFxModuleEnabled(sl()));
  }
  if (!sl.isRegistered<ToggleFxModule>()) {
    sl.registerLazySingleton(() => ToggleFxModule(sl()));
  }
  if (!sl.isRegistered<ListFxCurrencies>()) {
    sl.registerLazySingleton(() => ListFxCurrencies(sl()));
  }
  if (!sl.isRegistered<ListFxShopCurrencies>()) {
    sl.registerLazySingleton(() => ListFxShopCurrencies(sl()));
  }
  if (!sl.isRegistered<UpsertFxShopCurrencies>()) {
    sl.registerLazySingleton(() => UpsertFxShopCurrencies(sl()));
  }
  if (!sl.isRegistered<CreateFxRate>()) {
    sl.registerLazySingleton(() => CreateFxRate(sl()));
  }
  if (!sl.isRegistered<ListFxLatestRates>()) {
    sl.registerLazySingleton(() => ListFxLatestRates(sl()));
  }
  if (!sl.isRegistered<ListFxSessionRates>()) {
    sl.registerLazySingleton(() => ListFxSessionRates(sl()));
  }
  if (!sl.isRegistered<ListFxRateHistory>()) {
    sl.registerLazySingleton(() => ListFxRateHistory(sl()));
  }
  if (!sl.isRegistered<FindOpenFxSession>()) {
    sl.registerLazySingleton(() => FindOpenFxSession(sl()));
  }
  if (!sl.isRegistered<ListFxSessions>()) {
    sl.registerLazySingleton(() => ListFxSessions(sl()));
  }
  if (!sl.isRegistered<GetFxLiveBalances>()) {
    sl.registerLazySingleton(() => GetFxLiveBalances(sl()));
  }
  if (!sl.isRegistered<OpenFxSession>()) {
    sl.registerLazySingleton(() => OpenFxSession(sl()));
  }
  if (!sl.isRegistered<CloseFxSession>()) {
    sl.registerLazySingleton(() => CloseFxSession(sl()));
  }
  if (!sl.isRegistered<ConfirmFxSessionClose>()) {
    sl.registerLazySingleton(() => ConfirmFxSessionClose(sl()));
  }
  if (!sl.isRegistered<CancelFxPendingClose>()) {
    sl.registerLazySingleton(() => CancelFxPendingClose(sl()));
  }
  if (!sl.isRegistered<PreviewFxOperation>()) {
    sl.registerLazySingleton(() => PreviewFxOperation(sl()));
  }
  if (!sl.isRegistered<CreateFxOperation>()) {
    sl.registerLazySingleton(() => CreateFxOperation(sl()));
  }
  if (!sl.isRegistered<GetFxCustomerRequiredAboveFcfa>()) {
    sl.registerLazySingleton(() => GetFxCustomerRequiredAboveFcfa(sl()));
  }
  if (!sl.isRegistered<SetFxCustomerRequiredAboveFcfa>()) {
    sl.registerLazySingleton(() => SetFxCustomerRequiredAboveFcfa(sl()));
  }
  if (!sl.isRegistered<GetFxPrimaryWorkspace>()) {
    sl.registerLazySingleton(() => GetFxPrimaryWorkspace(sl()));
  }
  if (!sl.isRegistered<SetFxPrimaryWorkspace>()) {
    sl.registerLazySingleton(() => SetFxPrimaryWorkspace(sl()));
  }
  if (!sl.isRegistered<FxWorkspaceModeController>()) {
    sl.registerLazySingleton(FxWorkspaceModeController.new);
  }
  if (!sl.isRegistered<ListFxOperations>()) {
    sl.registerLazySingleton(() => ListFxOperations(sl()));
  }
  if (!sl.isRegistered<CreateFxMovement>()) {
    sl.registerLazySingleton(() => CreateFxMovement(sl()));
  }
  if (!sl.isRegistered<ListFxMovements>()) {
    sl.registerLazySingleton(() => ListFxMovements(sl()));
  }
  if (!sl.isRegistered<GetFxDailyReport>()) {
    sl.registerLazySingleton(() => GetFxDailyReport(sl()));
  }
  if (!sl.isRegistered<GetFxPeriodReport>()) {
    sl.registerLazySingleton(() => GetFxPeriodReport(sl()));
  }
  if (!sl.isRegistered<SyncFxExchangeFromRemote>()) {
    sl.registerLazySingleton(() => SyncFxExchangeFromRemote(sl()));
  }
  if (!sl.isRegistered<FxExchangeRemoteSyncAdapter>()) {
    sl.registerLazySingleton(
      () => FxExchangeRemoteSyncAdapter(sl<FxExchangeRepository>()),
    );
  }
}

/// Enregistre le module Notifications si absent (hot reload après ajout DI).
void ensureNotificationsDependencies() {
  if (sl.isRegistered<GetNotificationPreferences>()) return;

  if (!sl.isRegistered<NotificationsLocalDatasource>()) {
    sl.registerLazySingleton(() => NotificationsLocalDatasource(sl()));
  }
  if (!sl.isRegistered<NotificationsRemoteDatasource>()) {
    sl.registerLazySingleton(() => NotificationsRemoteDatasource(sl()));
  }
  if (!sl.isRegistered<NotificationFeedBuilder>()) {
    sl.registerLazySingleton(
      () => NotificationFeedBuilder(
        sl<NotificationsLocalDatasource>(),
        salesOrders: sl.isRegistered<SalesOrderLocalDatasource>()
            ? sl<SalesOrderLocalDatasource>()
            : null,
      ),
    );
  }
  if (!sl.isRegistered<NotificationRepository>()) {
    sl.registerLazySingleton<NotificationRepository>(
      () => NotificationRepositoryImpl(
        local: sl(),
        remote: sl(),
        apiRunner: sl(),
        feedBuilder: sl(),
      ),
    );
  }
  sl.registerLazySingleton(
    () => GetNotificationPreferences(sl<NotificationRepository>()),
  );
  sl.registerLazySingleton(
    () => UpdateNotificationPreferences(sl<NotificationRepository>()),
  );
  sl.registerLazySingleton(
    () => GetPendingNotifications(sl<NotificationRepository>()),
  );
  sl.registerLazySingleton(
    () => AckDebtReminderNotifications(sl<NotificationRepository>()),
  );
}

/// Enregistre le module Paramètres si absent (hot reload après ajout DI).
void ensureSettingsDependencies() {
  if (sl.isRegistered<GetShopConfiguration>()) return;

  if (!sl.isRegistered<SettingsValidationService>()) {
    sl.registerLazySingleton(() => const SettingsValidationService());
  }
  if (!sl.isRegistered<SettingsLocalDatasource>()) {
    sl.registerLazySingleton(() => SettingsLocalDatasource(sl(), sl()));
  }
  if (!sl.isRegistered<SettingsRemoteDatasource>()) {
    sl.registerLazySingleton(() => SettingsRemoteDatasource(sl()));
  }
  if (!sl.isRegistered<SettingsRepository>()) {
    sl.registerLazySingleton<SettingsRepository>(
      () => SettingsRepositoryImpl(
        local: sl(),
        remote: sl(),
        apiRunner: sl(),
        cloudSyncEnabler: sl(),
      ),
    );
  }
  if (!sl.isRegistered<GoogleDriveBackupService>()) {
    sl.registerLazySingleton(() => GoogleDriveBackupService());
  }
  if (!sl.isRegistered<AppUpdateService>()) {
    sl.registerLazySingleton(() => AppUpdateService(apiClient: sl()));
  }
  if (!sl.isRegistered<ShopBackupService>()) {
    sl.registerLazySingleton(() => ShopBackupService(sl()));
  }
  if (!sl.isRegistered<ProductDedupeService>()) {
    sl.registerLazySingleton(() => ProductDedupeService(sl()));
  }
  sl.registerLazySingleton(
    () => GetShopConfiguration(sl<SettingsRepository>()),
  );
  sl.registerLazySingleton(
    () => UpdateShopConfiguration(
      sl<SettingsRepository>(),
      sl<SettingsValidationService>(),
    ),
  );
  sl.registerLazySingleton(
    () => RecordShopBackup(sl<SettingsRepository>()),
  );
  sl.registerLazySingleton(
    () => CreateShopBackup(sl<ShopBackupService>(), sl<RecordShopBackup>()),
  );
  sl.registerLazySingleton(
    () => RestoreShopBackup(sl<ShopBackupService>()),
  );
  sl.registerLazySingleton(
    () => ExportShopJson(sl<ShopBackupService>()),
  );
  sl.registerLazySingleton(
    () => UpdateShopSyncSettings(sl<SettingsRepository>()),
  );
}

/// Enregistre le module Audit si absent (hot reload après ajout DI).
void ensureAuditDependencies() {
  if (sl.isRegistered<ListAuditLogs>()) return;

  if (!sl.isRegistered<AuditLabelService>()) {
    sl.registerLazySingleton(() => const AuditLabelService());
  }
  if (!sl.isRegistered<AuditMapper>()) {
    sl.registerLazySingleton(() => AuditMapper(sl()));
  }
  if (!sl.isRegistered<AuditLocalDatasource>()) {
    sl.registerLazySingleton(() => AuditLocalDatasource(sl(), sl()));
  }
  if (!sl.isRegistered<AuditRemoteDatasource>()) {
    sl.registerLazySingleton(() => AuditRemoteDatasource(sl(), sl()));
  }
  if (!sl.isRegistered<AuditRepository>()) {
    sl.registerLazySingleton<AuditRepository>(
      () => AuditRepositoryImpl(
        local: sl(),
        remote: sl(),
        apiRunner: sl(),
        mapper: sl(),
        labels: sl(),
      ),
    );
  }
  if (!sl.isRegistered<AuditPdfExporter>()) {
    sl.registerLazySingleton(() => const AuditPdfExporter());
  }
  sl.registerLazySingleton(() => ListAuditLogs(sl()));
  sl.registerLazySingleton(() => GetAuditLogDetail(sl()));
  sl.registerLazySingleton(() => GetAuditFilterOptions(sl()));
  sl.registerLazySingleton(() => ExportAuditLogs(sl()));
  sl.registerLazySingleton(() => GetEntityAuditHistory(sl()));
}

Future<void> initDependencies() async {
  final sharedPreferences = await SharedPreferences.getInstance();
  sl.registerSingleton<SharedPreferences>(sharedPreferences);
  sl.registerLazySingleton(() => OnboardingStorage(sl()));
  sl.registerLazySingleton(() => AuthFlowStorage(sl()));
  sl.registerLazySingleton(() => LastShopStorage(sl()));
  sl.registerLazySingleton(() => ApiSettingsStorage(sl()));

  sl.registerLazySingleton<FlutterSecureStorage>(() => SafeSecureStorage());
  sl.registerLazySingleton(() => DatabaseKeyStorage(sl()));
  sl.registerLazySingleton(() => AppDatabase(keyStorage: sl()));
  sl.registerLazySingleton(PinHasher.new);
  sl.registerLazySingleton(() => RecoveryTokenService(sl()));
  sl.registerLazySingleton(LockoutPolicy.new);
  sl.registerLazySingleton(() => SessionStorage(sl()));
  sl.registerLazySingleton(() => AuthCredentialsStorage(sl()));
  sl.registerLazySingleton(() => FormDraftStorage(sl()));
  sl.registerLazySingleton(() => DeviceIdStorage(sl()));
  ensureUiScaleDependencies();
  ensureThemeModeDependencies();
  ensureVoiceInputDependencies();
  ensureSubscriptionDependencies();
  await sl<DeviceIdStorage>().getOrCreate();
  sl.registerLazySingleton(Connectivity.new);
  final apiBaseUrl = sl<ApiSettingsStorage>().resolveEffectiveUrl();
  sl.registerLazySingleton(() => NetworkMonitor(
        connectivity: sl(),
        baseUrlProvider: () => sl<ApiClient>().baseUrl,
      )..start());
  sl.registerLazySingleton(() => NetworkInfo(
        sl(),
        networkMonitor: sl(),
        hostProvider: () {
          try {
            final url = sl<ApiClient>().baseUrl;
            return Uri.parse(url).host;
          } catch (_) {
            return null;
          }
        },
      ));
  sl.registerLazySingleton(ActiveShopContext.new);
  sl.registerLazySingleton(() => ApiClient(
        baseUrl: apiBaseUrl,
        credentials: sl<AuthCredentialsStorage>(),
        activeShop: sl<ActiveShopContext>(),
      ));
  sl.registerLazySingleton(() => FedaPayRemoteService(client: sl()));
  sl.registerLazySingleton(
    () => RemoteApiGuard(
      networkInfo: sl(),
      credentials: sl(),
      apiClient: sl(),
      cloudSessionRepair: sl(),
    ),
  );
  sl.registerLazySingleton(OnlineSessionPolicy.new);
  sl.registerLazySingleton(
    () => AppLockController(sl<SharedPreferences>()),
  );
  sl.registerLazySingleton(RecentPinProof.new);
  sl.registerLazySingleton(
    () => DeviceIdentityService(
      deviceIdStorage: sl(),
      storage: sl<FlutterSecureStorage>(),
    ),
  );
  sl.registerLazySingleton(
    () => CloudSessionRepairService(
      credentials: sl(),
      apiClient: sl(),
      networkInfo: sl(),
      recentPinProof: sl(),
      deviceIdentityService: sl(),
    ),
  );
  sl.registerLazySingleton(
    () => CloudSessionCoordinator(
      credentials: sl(),
      networkInfo: sl(),
      prefs: sl<SharedPreferences>(),
    ),
  );
  sl.registerLazySingleton(
    () => CloudSessionController(
      credentials: sl<AuthCredentialsStorage>(),
      apiClient: sl<ApiClient>(),
      networkInfo: sl<NetworkInfo>(),
    ),
  );
  sl.registerLazySingleton(
    () => RemoteApiRunner(
      apiGuard: sl(),
      sessionPolicy: sl(),
      networkInfo: sl(),
    ),
  );
  sl.registerLazySingleton(() => AuthRemoteDatasource(sl()));
  sl.registerLazySingleton(() => ShopRemoteDatasource(sl()));
  sl.registerLazySingleton(() => UserRemoteDatasource(sl()));
  sl.registerLazySingleton(() => RbacRemoteDatasource(sl()));
  sl.registerLazySingleton(LocalAuthentication.new);
  sl.registerLazySingleton(() => BiometricLocalDatasource(sl()));

  sl.registerLazySingleton(() => SettingsLocalDatasource(sl(), sl()));
  sl.registerLazySingleton(() => CloudSyncPreferences(sl()));
  sl.registerLazySingleton(
    () => CloudSyncEnabler(
      settingsLocal: sl(),
      preferences: sl(),
    ),
  );

  sl.registerLazySingleton<AuthRepository>(
    () {
      final repair = sl<CloudSessionRepairService>();
      final repo = AuthRepositoryImpl(
      database: sl(),
      pinHasher: sl(),
      lockoutPolicy: sl(),
      recoveryTokenService: sl(),
      sessionStorage: sl(),
      credentialsStorage: sl(),
      authFlowStorage: sl(),
      deviceIdStorage: sl(),
      activeShopContext: sl(),
      remote: sl(),
      networkInfo: sl(),
      apiClient: sl(),
      cloudSyncEnabler: sl(),
      cloudSessionRepair: repair,
      recentPinProof: sl(),
      onOnlineSessionReady: (shopId) {
        if (sl.isRegistered<SyncService>()) {
          sl<SyncService>().scheduleSync(shopId: shopId);
        }
      },
      onCloudSessionRestored: () {
        if (sl.isRegistered<CloudSessionCoordinator>()) {
          sl<CloudSessionCoordinator>().markCloudSessionValid();
        }
        repair.clearAwaitingState();
        if (sl.isRegistered<CloudSessionController>()) {
          sl<CloudSessionController>().refresh();
        }
      },
      onSessionEnded: () async {
        repair.clearAwaitingState();
        if (sl.isRegistered<CloudSessionController>()) {
          await sl<CloudSessionController>().refresh();
        }
      },
    );
      repair.registerPinLoginRepair(
        (proof) => repo.repairCloudSessionWithPin(
          pin: proof.pin,
          serverShopId: proof.serverShopId,
          localShopId: proof.localShopId,
          serverUserId: proof.serverUserId,
        ),
      );
      repair.onSessionRestored = () async {
        if (sl.isRegistered<CloudSessionCoordinator>()) {
          sl<CloudSessionCoordinator>().markCloudSessionValid();
        }
        repair.clearAwaitingState();
        if (sl.isRegistered<CloudSessionController>()) {
          await sl<CloudSessionController>().refresh();
        }
      };
      repair.onRepairExhausted = () => sl<CloudSessionCoordinator>()
          .handleInvalidRefreshToken(
            offerWhatsAppReconnect: true,
            skipGrace: true,
          );
      return repo;
    },
  );

  sl.registerLazySingleton(() => IsSetupComplete(sl()));
  sl.registerLazySingleton(() => WasLoggedOut(sl()));
  sl.registerLazySingleton(() => RestoreSession(sl()));
  sl.registerLazySingleton(() => HasRestorableSession(sl()));
  sl.registerLazySingleton(() => GetRestorableSessionShopId(sl()));
  sl.registerLazySingleton(() => GetLockScreen(sl()));
  sl.registerLazySingleton(() => LoginWithPin(sl()));
  sl.registerLazySingleton(() => UnlockWithPin(sl()));
  sl.registerLazySingleton(() => VerifyShopOwnerPin(sl()));
  sl.registerLazySingleton(() => LoginWithBiometric(sl(), sl()));
  sl.registerLazySingleton(() => UnlockWithBiometric(sl(), sl()));
  sl.registerLazySingleton(() => SetupOwner(sl()));
  sl.registerLazySingleton(() => RequestWhatsappOtp(sl()));
  sl.registerLazySingleton(() => VerifyWhatsappOtp(sl()));
  sl.registerLazySingleton(() => CompleteWhatsappLogin(sl()));
  sl.registerLazySingleton(() => EmergencyUnlock(sl()));
  sl.registerLazySingleton(() => EmergencyUnlockWithWhatsappOtp(sl()));
  sl.registerLazySingleton(() => ResetPinWithWhatsappOtp(sl()));
  sl.registerLazySingleton(() => EnableBiometric(sl()));
  sl.registerLazySingleton(() => DisableBiometric(sl()));
  sl.registerLazySingleton(() => ChangeUserPin(sl()));
  sl.registerLazySingleton(() => TouchSession(sl()));
  sl.registerLazySingleton(() => LockActiveSession(sl()));
  sl.registerLazySingleton(() => Logout(sl()));
  sl.registerLazySingleton(() => ListOwnedShops(sl()));
  sl.registerLazySingleton(() => SwitchShop(sl()));
  sl.registerLazySingleton(() => GetIdentityContext(sl()));
  sl.registerLazySingleton(() => TryResolveServerShopId(sl()));
  sl.registerLazySingleton(() => ListDeviceSessions(sl()));
  sl.registerLazySingleton(() => RevokeDeviceSession(sl()));

  sl.registerLazySingleton<ShopRepository>(
    () => ShopRepositoryImpl(
      remote: sl(),
      database: sl(),
      apiRunner: sl(),
      lastShopStorage: sl(),
    ),
  );
  sl.registerLazySingleton(() => ListShops(sl()));
  sl.registerLazySingleton(() => GetShop(sl()));
  sl.registerLazySingleton(() => CreateShop(sl()));
  sl.registerLazySingleton(() => UpdateShop(sl()));
  sl.registerLazySingleton(() => DeactivateShop(sl()));
  sl.registerLazySingleton(() => SetDefaultShop(sl()));

  sl.registerLazySingleton<UserRepository>(
    () => UserRepositoryImpl(
      remote: sl(),
      database: sl(),
      apiRunner: sl(),
    ),
  );
  sl.registerLazySingleton(() => ListShopUsers(sl()));
  sl.registerLazySingleton(() => GetUserAssignment(sl()));
  sl.registerLazySingleton(() => CreateShopUser(sl()));
  sl.registerLazySingleton(() => ChangeUserRole(sl()));
  sl.registerLazySingleton(() => DeactivateShopUser(sl()));
  sl.registerLazySingleton(() => AssignUserShop(sl()));
  sl.registerLazySingleton(() => GetUserShopAccess(sl()));
  sl.registerLazySingleton(() => SyncUserShopAccess(sl()));

  sl.registerLazySingleton<RbacRepository>(
    () => RbacRepositoryImpl(remote: sl(), apiRunner: sl()),
  );
  sl.registerLazySingleton(() => ListRoles(sl()));
  sl.registerLazySingleton(() => GetRoleDetail(sl()));
  sl.registerLazySingleton(() => GetPermissionsCatalog(sl()));
  sl.registerLazySingleton(() => GetMyPermissions(sl()));
  sl.registerLazySingleton(() => GetUserEffectivePermissions(sl()));
  sl.registerLazySingleton(() => ListUserPermissionOverrides(sl()));
  sl.registerLazySingleton(() => ReplaceUserPermissionOverrides(sl()));
  sl.registerLazySingleton(() => CreateShopRole(sl()));
  sl.registerLazySingleton(() => UpdateShopRole(sl()));
  sl.registerLazySingleton(() => DeleteShopRole(sl()));
  sl.registerLazySingleton(() => SetRolePermissions(sl()));
  sl.registerLazySingleton(
    () => RefreshSessionPermissions(
      getMyPermissions: sl(),
      credentials: sl(),
      authRepository: sl(),
    ),
  );

  sl.registerLazySingleton(() => DashboardAggregationService());
  sl.registerLazySingleton(() => DashboardLocalDatasource(sl()));
  ensureExpensesDependencies();
  ensureProcurementDependencies();
  ensureStockTransferDependencies();
  ensureSalesOrderDependencies();
  ensureCashSessionDependencies();
  ensureFxExchangeDependencies();
  sl.registerLazySingleton<DashboardRepository>(
    () => DashboardRepositoryImpl(
      localDatasource: sl(),
      expensesLocal: sl<ExpensesLocalDatasource>(),
    ),
  );
  sl.registerLazySingleton(() => GetDashboard(sl()));

  ensureReportsDependencies();
  ensureNotificationsDependencies();
  ensureSettingsDependencies();
  ensureAuditDependencies();

  sl.registerLazySingleton(() => const ProductValidationService());
  sl.registerLazySingleton(() => const CategoryValidationService());
  sl.registerLazySingleton(() => InventoryLocalDatasource(sl()));
  sl.registerLazySingleton(() => ProductPricingLocalDatasource(sl()));
  sl.registerLazySingleton(() => const ProductPricingService());
  sl.registerLazySingleton(() => InventoryRemoteDatasource(sl()));
  sl.registerLazySingleton<InventoryRepository>(
    () => InventoryRepositoryImpl(
      local: sl(),
      remote: sl(),
      apiGuard: sl(),
      syncPolicy: sl(),
      validation: sl(),
      categoryValidation: sl(),
      recorder: sl(),
    ),
  );
  sl.registerLazySingleton(() => ListProducts(sl()));
  sl.registerLazySingleton(() => ListCategories(sl()));
  sl.registerLazySingleton(() => ListCategoriesWithStats(sl()));
  sl.registerLazySingleton(() => CreateCategory(sl()));
  sl.registerLazySingleton(() => UpdateCategory(sl()));
  sl.registerLazySingleton(() => DeleteCategory(sl()));
  sl.registerLazySingleton(() => GetProductDetail(sl()));
  sl.registerLazySingleton(() => CreateProduct(sl()));
  sl.registerLazySingleton(() => UpdateProduct(sl()));
  sl.registerLazySingleton(() => ArchiveProduct(sl()));
  sl.registerLazySingleton(() => AdjustProductStock(sl()));
  sl.registerLazySingleton(() => const StockValuationService());
  sl.registerLazySingleton(
    () => StockValuationLocalDatasource(
      db: sl(),
      lotDatasource: InventoryLotLocalDatasource(sl()),
      service: sl(),
    ),
  );
  sl.registerLazySingleton(() => GetStockValuationSummary(sl()));
  sl.registerLazySingleton(() => GetProductSalesVelocity(sl()));

  sl.registerLazySingleton(() => const SaleValidationService());
  sl.registerLazySingleton(() => const ReceiptFormatterService());
  sl.registerLazySingleton(
    () => SalesLocalDatasource(
      sl(),
      receipts: ReceiptNumberService(() => sl<DeviceIdStorage>().shortDeviceTag),
    ),
  );
  sl.registerLazySingleton(() => CustomerProductPriceLocalDatasource(sl()));
  sl.registerLazySingleton(() => SalesRemoteDatasource(sl()));
  sl.registerLazySingleton(() => const CustomerValidationService());
  sl.registerLazySingleton(() => CustomersLocalDatasource(sl()));
  sl.registerLazySingleton(() => CustomersRemoteDatasource(sl()));
  sl.registerLazySingleton<CustomerRepository>(
    () => CustomerRepositoryImpl(
      local: sl(),
      remote: sl(),
      debtsLocal: sl(),
      salesLocal: sl(),
      apiGuard: sl(),
      syncPolicy: sl(),
      recorder: sl(),
      validation: sl(),
    ),
  );
  sl.registerLazySingleton(() => ListCustomers(sl()));
  sl.registerLazySingleton(() => GetCustomer(sl()));
  sl.registerLazySingleton(() => ListCustomerSales(sl()));
  sl.registerLazySingleton(() => ListCustomerSalesLifetime(sl()));
  sl.registerLazySingleton(() => ListDebtors(sl()));
  sl.registerLazySingleton(() => GetDebtReminder(sl()));
  sl.registerLazySingleton(() => CreateCustomer(sl()));
  sl.registerLazySingleton(() => UpdateCustomer(sl()));
  sl.registerLazySingleton(() => ArchiveCustomer(sl()));

  sl.registerLazySingleton(() => const DebtValidationService());
  sl.registerLazySingleton(() => DebtsLocalDatasource(sl()));
  sl.registerLazySingleton(() => DebtsRemoteDatasource(sl()));
  sl.registerLazySingleton<DebtRepository>(
    () => DebtRepositoryImpl(
      local: sl(),
      remote: sl(),
      customersLocal: sl(),
      apiGuard: sl(),
      validation: sl(),
      recorder: sl(),
      notificationOrchestrator: sl(),
    ),
  );
  sl.registerLazySingleton(() => ListCustomerDebts(sl()));
  sl.registerLazySingleton(() => ListForgivenDebts(sl()));
  sl.registerLazySingleton(() => ListPaidDebts(sl()));
  sl.registerLazySingleton(() => GetDebt(sl()));
  sl.registerLazySingleton(() => GetDebtDetail(sl()));
  sl.registerLazySingleton(() => GetDebtDetailReminder(sl()));
  sl.registerLazySingleton(() => RecordDebtPayment(sl()));
  sl.registerLazySingleton(() => ForgiveDebt(sl()));

  sl.registerLazySingleton<SaleRepository>(
    () => SaleRepositoryImpl(
      local: sl(),
      remote: sl(),
      apiGuard: sl(),
      syncPolicy: sl(),
      cashSessionsLocal: sl(),
      validation: sl(),
      recorder: sl(),
    ),
  );
  sl.registerLazySingleton(() => ListSales(sl()));
  sl.registerLazySingleton(() => GetSale(sl()));
  sl.registerLazySingleton(() => ListSaleCustomers(sl()));
  sl.registerLazySingleton(() => CreateStandardSale(sl()));
  sl.registerLazySingleton(() => CreateDraftSale(sl()));
  sl.registerLazySingleton(() => SubmitSale(sl()));
  sl.registerLazySingleton(() => UpdatePendingSale(sl()));
  sl.registerLazySingleton(() => ListPendingSales(sl()));
  sl.registerLazySingleton(() => TakeoverSale(sl()));
  sl.registerLazySingleton(() => ReleaseTakeover(sl()));
  sl.registerLazySingleton(() => ReturnSale(sl()));
  sl.registerLazySingleton(() => CompleteSale(sl()));
  sl.registerLazySingleton(() => CreateQuickSale(sl()));
  sl.registerLazySingleton(() => ConvertQuickSaleToStandard(sl()));
  sl.registerLazySingleton(() => CancelSale(sl()));
  sl.registerLazySingleton(() => DeleteDraftSale(sl()));
  sl.registerLazySingleton(() => ListSaleReplacements(sl()));
  sl.registerLazySingleton(() => GetSaleReturnedQuantities(sl()));
  sl.registerLazySingleton(() => CreateSaleReplacement(sl()));

  sl.registerLazySingleton(() => CustomerRemoteSyncAdapter(sl<CustomerRepository>()));
  sl.registerLazySingleton(() => InventoryRemoteSyncAdapter(sl<InventoryRepository>()));
  sl.registerLazySingleton(() => SalesRemoteSyncAdapter(sl<SaleRepository>()));
  sl.registerLazySingleton(() => DebtsRemoteSyncAdapter(sl<DebtRepository>()));
  sl.registerLazySingleton(
    () => ExpensesRemoteSyncAdapter(sl<ExpenseRepository>()),
  );
  sl.registerLazySingleton(
    () => ProcurementRemoteSyncAdapter(sl<ProcurementRepository>()),
  );
  sl.registerLazySingleton(
    () => StockTransferRemoteSyncAdapter(sl<StockTransferRepository>()),
  );
  sl.registerLazySingleton(
    () => SalesOrderRemoteSyncAdapter(sl<SalesOrderRepository>()),
  );
  sl.registerLazySingleton(
    () => SyncPolicy(
      sl(),
      sl(),
      sl.isRegistered<SubscriptionController>() ? sl<SubscriptionController>() : null,
    ),
  );
  sl.registerLazySingleton(() => SyncQueueDatasource(sl()));
  sl.registerLazySingleton(() => LocalAuditWriter(sl()));
  sl.registerLazySingleton(
    () => SyncConflictService(
      db: sl(),
      queue: sl(),
      auditWriter: sl(),
      customersLocal: sl(),
      customersRemote: sl(),
      salesOrderLocal: sl.isRegistered<SalesOrderLocalDatasource>()
          ? sl<SalesOrderLocalDatasource>()
          : null,
      salesOrderRemote: sl.isRegistered<SalesOrderRemoteDatasource>()
          ? sl<SalesOrderRemoteDatasource>()
          : null,
    ),
  );
  sl.registerLazySingleton(
    () => LocalWriteSyncRecorder(
      policy: sl(),
      queue: sl(),
      onEnqueued: (shopId) => sl<SyncService>().scheduleSync(
        shopId: shopId,
        trigger: SyncTrigger.outboxEnqueued,
      ),
    ),
  );
  sl.registerLazySingleton(
    () => SyncQueueProcessor(
      queue: sl(),
      apiGuard: sl(),
      customersLocal: sl(),
      customersRemote: sl(),
      inventoryLocal: sl(),
      inventoryRemote: sl(),
      salesLocal: sl(),
      salesRemote: sl(),
      debtsLocal: sl(),
      debtsRemote: sl(),
      expensesLocal: sl(),
      expensesRemote: sl(),
      cashSessionsLocal: sl(),
      cashSessionsRemote: sl(),
      calculatorsLocal: sl(),
      calculatorsRemote: sl(),
      procurementLocal: sl(),
      procurementRemote: sl(),
      stockTransferLocal: sl(),
      stockTransferRemote: sl(),
      fxExchangeLocal: sl(),
      fxExchangeRemote: sl(),
      salesOrderLocal: sl(),
      salesOrderRemote: sl(),
      subscriptionController: sl.isRegistered<SubscriptionController>() ? sl<SubscriptionController>() : null,
    ),
  );
  sl.registerLazySingleton(
    () => SyncService(
      connectivity: sl(),
      networkInfo: sl(),
      networkMonitor: sl(),
      apiGuard: sl(),
      policy: sl(),
      queue: sl(),
      processor: sl(),
      ports: [
        sl<CustomerRemoteSyncAdapter>(),
        sl<InventoryRemoteSyncAdapter>(),
        sl<SalesRemoteSyncAdapter>(),
        sl<DebtsRemoteSyncAdapter>(),
        sl<ExpensesRemoteSyncAdapter>(),
        sl<CashSessionsRemoteSyncAdapter>(),
        sl<CalculatorsRemoteSyncAdapter>(),
        sl<ProcurementRemoteSyncAdapter>(),
        sl<StockTransferRemoteSyncAdapter>(),
        sl<FxExchangeRemoteSyncAdapter>(),
        sl<SalesOrderRemoteSyncAdapter>(),
      ],
      settingsLocal: sl(),
      activeShop: sl(),
      onServerContact: () async {
        await sl<CloudSessionController>().recordContact();
        sl<CloudSessionRepairService>().clearAwaitingState();
        sl<CloudSessionCoordinator>().markCloudSessionValid();
        if (sl.isRegistered<SubscriptionController>()) {
          sl<SubscriptionController>().refreshFromRemote();
        }
      },
      subscriptionController: sl.isRegistered<SubscriptionController>() ? sl<SubscriptionController>() : null,
    ),
  );

  sl.registerLazySingleton(() => CalculatorsLocalDatasource(sl()));
  sl.registerLazySingleton(() => CalculatorsRemoteDatasource(sl()));
  sl.registerLazySingleton<CalculatorsRepository>(
    () => CalculatorsRepositoryImpl(
      local: sl(),
      remote: sl(),
      apiGuard: sl(),
      recorder: sl(),
    ),
  );
  sl.registerLazySingleton(() => CalculatorsRemoteSyncAdapter(sl<CalculatorsRepository>()));
  sl.registerFactory(() => CalculatorsBloc(repository: sl()));

  sl.registerLazySingleton(LocalNotificationService.new);
  sl.registerLazySingleton(NotificationDeepLinkHandler.new);
  sl.registerLazySingleton(
    () => NotificationOrchestrator(
      getPending: sl(),
      ackDebtReminders: sl(),
      localNotifications: sl(),
      deepLinks: sl(),
      preferences: sl(),
    ),
  );

  sl.registerFactory(
    () => AppSessionBloc(
      isSetupComplete: sl(),
      wasLoggedOut: sl(),
      hasRestorableSession: sl(),
      getRestorableSessionShopId: sl(),
      restoreSession: sl(),
      getLockScreen: sl(),
      loginWithPin: sl(),
      unlockWithPin: sl(),
      loginWithBiometric: sl(),
      unlockWithBiometric: sl(),
      setupOwner: sl(),
      emergencyUnlock: sl(),
      emergencyUnlockWithWhatsappOtp: sl(),
      logout: sl(),
      listOwnedShops: sl(),
      switchShop: sl(),
      tryResolveServerShopId: sl(),
      requestWhatsappOtp: sl(),
      verifyWhatsappOtp: sl(),
      completeWhatsappLogin: sl(),
      lastShopStorage: sl(),
      syncService: sl(),
      appLockController: sl(),
      cloudSessionRepairService:
          sl.isRegistered<CloudSessionRepairService>() ? sl() : null,
      cloudSessionController:
          sl.isRegistered<CloudSessionController>() ? sl() : null,
    ),
  );
}

/// Services non critiques pour l'affichage initial (notifications, sync).
Future<void> initDeferredServices() async {
  await sl<NotificationOrchestrator>().initialize();
  sl<SyncService>().start();
}

/// Enregistre le contrôleur d'abonnement si absent.
void ensureSubscriptionDependencies() {
  if (!sl.isRegistered<SubscriptionRemoteService>()) {
    sl.registerLazySingleton(() => SubscriptionRemoteService(sl()));
  }
  if (!sl.isRegistered<SubscriptionController>()) {
    sl.registerLazySingleton<SubscriptionController>(
      () => SubscriptionController(
        remoteService: sl<SubscriptionRemoteService>(),
        prefs: sl.isRegistered<SharedPreferences>() ? sl<SharedPreferences>() : null,
      ),
    );
  }
}
