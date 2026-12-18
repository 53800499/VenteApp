import 'dart:async';

import '../../../../core/database/app_database.dart' as db;
import '../../../../core/errors/failures.dart';
import '../../../../core/network/remote_api_guard.dart';
import '../../../../core/sync/local_write_sync_recorder.dart';
import '../../../../core/sync/sync_policy.dart';
import '../../../../core/sync/sync_pull_entity.dart';
import '../../../cash_sessions/data/datasources/local/cash_sessions_local_datasource.dart';
import '../../domain/entities/sale_entities.dart';
import '../../domain/repositories/sale_repository.dart';
import '../../domain/services/sale_validation_service.dart';
import '../datasources/local/sales_local_datasource.dart';
import '../datasources/remote/sales_remote_datasource.dart';
import '../models/sale_api_models.dart';

class SaleRepositoryImpl implements SaleRepository {
  SaleRepositoryImpl({
    required SalesLocalDatasource local,
    required SalesRemoteDatasource remote,
    required RemoteApiGuard apiGuard,
    required SyncPolicy syncPolicy,
    CashSessionsLocalDatasource? cashSessionsLocal,
    SaleValidationService? validation,
    LocalWriteSyncRecorder? recorder,
  })  : _local = local,
        _remote = remote,
        _apiGuard = apiGuard,
        _syncPolicy = syncPolicy,
        _cashSessionsLocal = cashSessionsLocal,
        _validation = validation ?? const SaleValidationService(),
        _recorder = recorder;

  final SalesLocalDatasource _local;
  final SalesRemoteDatasource _remote;
  final RemoteApiGuard _apiGuard;
  final SyncPolicy _syncPolicy;
  final CashSessionsLocalDatasource? _cashSessionsLocal;
  final SaleValidationService _validation;
  final LocalWriteSyncRecorder? _recorder;

  Future<void> _assertOpenCashSession(int shopId) async {
    final open = await _cashSessionsLocal?.findOpenSession(shopId);
    if (open == null) {
      throw const CashSessionRequiredFailure();
    }
  }

  @override
  Future<List<SaleListRow>> listSales({
    required int shopId,
    SaleListFilters filters = const SaleListFilters(),
  }) {
    return _local.listSales(shopId: shopId, filters: filters);
  }

  @override
  Future<Sale> getSale({
    required int shopId,
    required int saleId,
  }) async {
    final sale = await _local.findSale(shopId, saleId);
    if (sale == null) {
      throw const NotFoundFailure('Vente introuvable.');
    }
    return sale;
  }

  @override
  Future<List<SaleCustomerOption>> listCustomers({
    required int shopId,
    String search = '',
  }) {
    return _local.listCustomers(shopId: shopId, search: search);
  }

  @override
  Future<Sale> createStandardSale({
    required int shopId,
    required int userId,
    required CreateStandardSaleInput input,
    int? serverShopId,
    int? serverUserId,
  }) async {
    await _assertOpenCashSession(shopId);
    _validation.assertStandardCart(input.items);

    final snapshots = <({
      db.Product product,
      SaleLineDraft line,
      int lineTotal,
    })>[];

    for (final line in input.items) {
      final product = await _local.findProduct(shopId, line.productId);
      if (product == null) {
        throw NotFoundFailure('Produit #${line.productId} introuvable.');
      }

      final unitPrice =
          line.unitPrice > 0 ? line.unitPrice : product.priceSell;
      final resolvedLine = SaleLineDraft(
        productId: line.productId,
        quantity: line.quantity,
        unitPrice: unitPrice,
        lineDiscountAmount: line.lineDiscountAmount,
        allowDeficit: line.allowDeficit,
        deficitReason: line.deficitReason,
      );

      _validation.assertStockAvailable(
        product.name,
        product.quantityInStock,
        resolvedLine.quantity,
        allowDeficit: resolvedLine.allowDeficit,
      );

      snapshots.add((
        product: product,
        line: resolvedLine,
        lineTotal: _validation.computeLineTotal(resolvedLine),
      ));
    }

    final totals = _validation.computeTotals(
      snapshots.map((s) => s.line).toList(),
      input.discountAmount,
      input.payment,
    );
    _validation.assertCustomerForCredit(
      input.customerId,
      totals.amountCredit,
    );

    if (input.customerId != null) {
      final customer = await _local.findCustomer(shopId, input.customerId!);
      if (customer == null) {
        throw const NotFoundFailure('Client introuvable dans cette boutique.');
      }
    }

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final receiptNumber = await _local.nextReceiptNumber(shopId, timestamp);

    final sale = await _local.createStandardSale(
      shopId: shopId,
      userId: userId,
      receiptNumber: receiptNumber,
      customerId: input.customerId,
      totals: totals,
      paymentMethod: input.payment.method,
      snapshots: snapshots,
      note: input.note,
      timestamp: timestamp,
    );

    unawaited(
      _finalizeStandardSaleSync(
        shopId: shopId,
        sale: sale,
        input: input,
        snapshots: snapshots,
        totals: totals,
        customerId: input.customerId,
      ),
    );

    return sale;
  }

  @override
  Future<Sale> createDraftSale({
    required int shopId,
    required int userId,
    required CreateStandardSaleInput input,
  }) async {
    _validation.assertStandardCart(input.items);

    final snapshots = <({
      db.Product product,
      SaleLineDraft line,
      int lineTotal,
    })>[];

    for (final line in input.items) {
      final product = await _local.findProduct(shopId, line.productId);
      if (product == null) {
        throw NotFoundFailure('Produit #${line.productId} introuvable.');
      }

      final unitPrice =
          line.unitPrice > 0 ? line.unitPrice : product.priceSell;
      final resolvedLine = SaleLineDraft(
        productId: line.productId,
        quantity: line.quantity,
        unitPrice: unitPrice,
        lineDiscountAmount: line.lineDiscountAmount,
      );

      snapshots.add((
        product: product,
        line: resolvedLine,
        lineTotal: _validation.computeLineTotal(resolvedLine),
      ));
    }

    final totals = _validation.computeTotals(
      snapshots.map((s) => s.line).toList(),
      input.discountAmount,
      input.payment,
      requirePayment: false,
    );

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final receiptNumber = await _local.nextReceiptNumber(shopId, timestamp);

    final sale = await _local.createDraftSale(
      shopId: shopId,
      userId: userId,
      receiptNumber: receiptNumber,
      customerId: input.customerId,
      totals: totals,
      snapshots: snapshots,
      note: input.note,
      timestamp: timestamp,
    );

    return sale;
  }

  @override
  Future<Sale> submitSale({
    required int shopId,
    required int userId,
    required int saleId,
  }) {
    return _local.submitSale(shopId: shopId, userId: userId, saleId: saleId);
  }

  @override
  Future<Sale> updatePendingSale({
    required int shopId,
    required int userId,
    required int saleId,
    required CreateStandardSaleInput input,
  }) async {
    _validation.assertStandardCart(input.items);

    final snapshots = <({
      db.Product product,
      SaleLineDraft line,
      int lineTotal,
    })>[];

    for (final line in input.items) {
      final product = await _local.findProduct(shopId, line.productId);
      if (product == null) {
        throw NotFoundFailure('Produit #${line.productId} introuvable.');
      }

      final unitPrice =
          line.unitPrice > 0 ? line.unitPrice : product.priceSell;
      final resolvedLine = SaleLineDraft(
        productId: line.productId,
        quantity: line.quantity,
        unitPrice: unitPrice,
        lineDiscountAmount: line.lineDiscountAmount,
      );

      snapshots.add((
        product: product,
        line: resolvedLine,
        lineTotal: _validation.computeLineTotal(resolvedLine),
      ));
    }

    final totals = _validation.computeTotals(
      snapshots.map((s) => s.line).toList(),
      input.discountAmount,
      input.payment,
      requirePayment: false,
    );

    return _local.updatePendingSale(
      shopId: shopId,
      userId: userId,
      saleId: saleId,
      totals: totals,
      customerId: input.customerId,
      snapshots: snapshots,
      note: input.note,
    );
  }

  @override
  Future<List<SaleListRow>> listPendingSales({
    required int shopId,
  }) {
    return _local.listPendingSales(shopId: shopId);
  }

  @override
  Future<Sale> takeoverSale({
    required int shopId,
    required int saleId,
    required int cashierId,
  }) {
    return _local.takeoverSale(shopId: shopId, saleId: saleId, cashierId: cashierId);
  }

  @override
  Future<Sale> releaseTakeover({
    required int shopId,
    required int saleId,
    required int cashierId,
  }) {
    return _local.releaseTakeover(shopId: shopId, saleId: saleId, cashierId: cashierId);
  }

  @override
  Future<Sale> returnSale({
    required int shopId,
    required int saleId,
    required int cashierId,
    required String reason,
  }) {
    if (reason.trim().isEmpty) {
      throw const ValidationFailure('Le motif du retour est obligatoire.');
    }
    return _local.returnSale(shopId: shopId, saleId: saleId, cashierId: cashierId, reason: reason.trim());
  }

  @override
  Future<Sale> completeSale({
    required int shopId,
    required int saleId,
    required int cashierId,
    required PaymentDraft payment,
    String? note,
  }) async {
    await _assertOpenCashSession(shopId);
    return _local.completeSale(
      shopId: shopId,
      saleId: saleId,
      cashierId: cashierId,
      payment: payment,
      note: note,
    );
  }

  Future<void> _finalizeStandardSaleSync({
    required int shopId,
    required Sale sale,
    required CreateStandardSaleInput input,
    required List<({
      db.Product product,
      SaleLineDraft line,
      int lineTotal,
    })> snapshots,
    required ComputedSaleTotals totals,
    required int? customerId,
  }) async {
    await _trySyncStandardSale(
      shopId: shopId,
      sale: sale,
      input: input,
      snapshots: snapshots,
      totals: totals,
      customerId: customerId,
    );
    await _recordSaleIfPending(shopId: shopId, saleId: sale.id);
  }

  Future<void> _recordSaleIfPending({
    required int shopId,
    required int saleId,
  }) async {
    final serverId = await _local.findSaleServerId(shopId, saleId);
    if (serverId == null) {
      await _recorder?.recordSaleStandard(shopId: shopId, saleId: saleId);
    }
  }

  Future<void> _trySyncStandardSale({
    required int shopId,
    required Sale sale,
    required CreateStandardSaleInput input,
    required List<({
      db.Product product,
      SaleLineDraft line,
      int lineTotal,
    })> snapshots,
    required ComputedSaleTotals totals,
    required int? customerId,
  }) async {
    final productIds = input.items.map((l) => l.productId).toList();
    if (!await _local.allProductsHaveServerId(shopId, productIds)) {
      await _local.markSaleSyncPending(sale.id);
      return;
    }

    try {
      await _apiGuard.ensureReady();

      int? remoteCustomerId;
      if (customerId != null) {
        final customer = await _local.findCustomer(shopId, customerId);
        remoteCustomerId = int.tryParse(customer?.serverId ?? '');
        if (totals.amountCredit > 0 && remoteCustomerId == null) {
          await _local.markSaleSyncPending(sale.id);
          return;
        }
      }

      final remote = await _remote.createStandardSale(
        CreateStandardSaleApiRequest(
          items: snapshots
              .map(
                (snap) => SaleLineApiRequest(
                  productId: int.parse(snap.product.serverId!),
                  quantity: snap.line.quantity,
                  unitPrice: snap.line.unitPrice,
                  lineDiscountAmount: snap.line.lineDiscountAmount,
                ),
              )
              .toList(),
          discountAmount: input.discountAmount,
          customerId: remoteCustomerId,
          payment: SalePaymentApiRequest(
            method: input.payment.method,
            amountCash: totals.amountCash,
            amountMomo: totals.amountMomo,
            amountCredit: totals.amountCredit,
          ),
          note: input.note,
          receiptNumber: sale.receiptNumber,
        ),
      );

      await _local.markSaleSynced(
        saleId: sale.id,
        serverId: '${remote.id}',
      );
    } on Failure {
      await _local.markSaleSyncPending(sale.id);
    } catch (_) {
      await _local.markSaleSyncPending(sale.id);
    }
  }

  @override
  Future<Sale> createQuickSale({
    required int shopId,
    required int userId,
    required CreateQuickSaleInput input,
  }) async {
    await _assertOpenCashSession(shopId);
    final totals = _validation.computeQuickTotals(
      input.totalAmount,
      input.payment,
    );

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final receiptNumber = await _local.nextReceiptNumber(shopId, timestamp);

    final sale = await _local.createQuickSale(
      shopId: shopId,
      userId: userId,
      receiptNumber: receiptNumber,
      totals: totals,
      paymentMethod: input.payment.method,
      note: input.note,
      timestamp: timestamp,
    );

    await _recorder?.recordSaleQuick(
      shopId: shopId,
      saleId: sale.id,
      payload: {
        'receiptNumber': sale.receiptNumber,
        'totalAmount': input.totalAmount,
        'payment': SalePaymentApiRequest(
          method: input.payment.method,
          amountCash: totals.amountCash,
          amountMomo: totals.amountMomo,
          amountCredit: totals.amountCredit,
        ).toJson(),
        if (input.note != null && input.note!.isNotEmpty) 'note': input.note,
      },
    );

    return sale;
  }

  @override
  Future<Sale> convertQuickSaleToStandard({
    required int shopId,
    required int userId,
    required int saleId,
    required ConvertQuickSaleInput input,
  }) async {
    await _assertOpenCashSession(shopId);
    final sale = await _local.findSale(shopId, saleId);
    if (sale == null) {
      throw const NotFoundFailure('Vente introuvable.');
    }
    _validation.assertConvertibleQuickSale(sale);
    _validation.assertStandardCart(input.items);

    final snapshots = <({
      db.Product product,
      SaleLineDraft line,
      int lineTotal,
    })>[];

    for (final line in input.items) {
      final product = await _local.findProduct(shopId, line.productId);
      if (product == null) {
        throw NotFoundFailure('Produit #${line.productId} introuvable.');
      }

      final unitPrice =
          line.unitPrice > 0 ? line.unitPrice : product.priceSell;
      final resolvedLine = SaleLineDraft(
        productId: line.productId,
        quantity: line.quantity,
        unitPrice: unitPrice,
        lineDiscountAmount: line.lineDiscountAmount,
        allowDeficit: line.allowDeficit,
        deficitReason: line.deficitReason,
      );

      _validation.assertStockAvailable(
        product.name,
        product.quantityInStock,
        resolvedLine.quantity,
        allowDeficit: resolvedLine.allowDeficit,
      );

      snapshots.add((
        product: product,
        line: resolvedLine,
        lineTotal: _validation.computeLineTotal(resolvedLine),
      ));
    }

    final totals = _validation.computeTotals(
      snapshots.map((s) => s.line).toList(),
      input.discountAmount,
      PaymentDraft(
        method: sale.paymentMethod,
        amountCash: sale.amountCash,
        amountMomo: sale.amountMomo,
        amountCredit: sale.amountCredit,
      ),
    );
    _validation.assertConversionTotalsMatch(
      totals: totals,
      quickSaleTotal: sale.totalAmount,
    );

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final converted = await _local.convertQuickSaleToStandard(
      shopId: shopId,
      userId: userId,
      saleId: saleId,
      totals: totals,
      snapshots: snapshots,
      timestamp: timestamp,
    );

    unawaited(
      _finalizeStandardSaleSync(
        shopId: shopId,
        sale: converted,
        input: CreateStandardSaleInput(
          items: input.items,
          discountAmount: input.discountAmount,
          payment: PaymentDraft(
            method: sale.paymentMethod,
            amountCash: sale.amountCash,
            amountMomo: sale.amountMomo,
            amountCredit: sale.amountCredit,
          ),
        ),
        snapshots: snapshots,
        totals: totals,
        customerId: sale.customerId,
      ),
    );

    return converted;
  }

  @override
  Future<void> deleteDraftSale({
    required int shopId,
    required int saleId,
  }) async {
    final sale = await _local.findSale(shopId, saleId);
    if (sale == null) {
      throw const NotFoundFailure('Vente introuvable.');
    }
    if (!sale.isDraft) {
      throw const ConflictFailure('Seuls les brouillons peuvent être supprimés.');
    }
    await _local.deleteDraftSale(shopId: shopId, saleId: saleId);
  }

  @override
  Future<void> cancelSale({
    required int shopId,
    required int userId,
    required int saleId,
    required String reason,
    required bool isOwner,
  }) async {
    if (!isOwner) {
      throw const UnauthorizedFailure(
        'Seul le patron peut annuler une vente.',
      );
    }

    _validation.assertCancelReason(reason);

    final sale = await _local.findSale(shopId, saleId);
    if (sale == null) {
      throw const NotFoundFailure('Vente introuvable.');
    }
    if (sale.isCancelled) {
      throw const ConflictFailure('Cette vente est déjà annulée.');
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    _validation.assertCancelWindow(sale.createdAt, now);

    final debt = await _local.findDebtBySale(shopId, saleId);
    if (debt != null && debt.amountPaid > 0) {
      throw const ConflictFailure(
        'Impossible d\'annuler : un paiement partiel a été enregistré sur la dette.',
      );
    }

    await _local.cancelSale(
      shopId: shopId,
      userId: userId,
      saleId: saleId,
      reason: reason.trim(),
      timestamp: now,
    );

    await _recorder?.recordSaleCancel(
      shopId: shopId,
      saleId: saleId,
      reason: reason.trim(),
    );
  }

  @override
  Future<void> syncFromRemote({required int shopId, bool force = false}) async {
    if (!await _syncPolicy.shouldPullEntity(
      shopId: shopId,
      entity: SyncPullEntity.sales,
      force: force,
    )) {
      return;
    }

    await _apiGuard.ensureReady();
    final userId = await _local.resolveDefaultUserId(shopId);
    if (userId == null) return;

    final remoteSales = await _remote.listSales();
    final detailJobs = <Future<void> Function()>[];

    for (final sale in remoteSales) {
      await _local.upsertSaleListItemFromRemote(
        shopId: shopId,
        userId: userId,
        remote: sale,
      );

      if (sale.saleType != 'standard') continue;

      final serverId = '${sale.id}';
      final needsItems = !await _local.hasSaleItems(shopId, serverId);
      final needsUnitCostBackfill =
          !needsItems && await _local.saleItemsNeedUnitCostBackfill(shopId, serverId);
      final needsPayment =
          await _local.saleNeedsPaymentDetail(shopId, serverId);
      if (!needsItems && !needsUnitCostBackfill && !needsPayment) continue;

      final saleId = sale.id;
      detailJobs.add(() async {
        try {
          final detail = await _remote.getSale(saleId);
          if (needsItems || needsUnitCostBackfill) {
            await _local.upsertSaleItemsFromRemote(
              shopId: shopId,
              serverId: serverId,
              items: detail.items,
            );
          }
          if (needsPayment) {
            await _local.upsertSalePaymentDetailFromRemote(
              shopId: shopId,
              detail: detail,
            );
          }
        } catch (_) {
          // Ignore single sale detail fetch error
        }
      });
    }

    await _runWithConcurrency(detailJobs, maxConcurrent: 3);

    await _syncPolicy.markEntitySynced(
      shopId: shopId,
      entity: SyncPullEntity.sales,
    );
  }

  @override
  Future<List<SaleReplacement>> listReplacementsForSale({
    required int shopId,
    required int saleId,
  }) {
    return _local.listReplacementsForSale(shopId: shopId, saleId: saleId);
  }

  @override
  Future<Map<int, int>> returnedQuantitiesBySaleItem({
    required int shopId,
    required int saleId,
  }) {
    return _local.returnedQuantitiesBySaleItem(
      shopId: shopId,
      saleId: saleId,
    );
  }

  @override
  Future<SaleReplacement> createSaleReplacement({
    required int shopId,
    required int userId,
    required CreateSaleReplacementInput input,
  }) async {
    final sale = await _local.findSale(shopId, input.saleId);
    if (sale == null) {
      throw const NotFoundFailure('Vente introuvable.');
    }
    if (sale.isCancelled) {
      throw const ValidationFailure(
        'Impossible de remplacer une vente annulée.',
      );
    }
    if (sale.saleType != SaleType.standard) {
      throw const ValidationFailure(
        'Le remplacement n\'est possible que sur une vente standard.',
      );
    }
    if (input.items.isEmpty) {
      throw const ValidationFailure(
        'Ajoutez au moins une ligne de remplacement.',
      );
    }

    final replacement = await _local.createSaleReplacement(
      shopId: shopId,
      userId: userId,
      saleId: input.saleId,
      items: input.items,
      notes: input.notes,
    );

    unawaited(
      _trySyncReplacement(
        shopId: shopId,
        saleId: input.saleId,
        replacement: replacement,
        input: input,
      ),
    );

    return replacement;
  }

  Future<void> _trySyncReplacement({
    required int shopId,
    required int saleId,
    required SaleReplacement replacement,
    required CreateSaleReplacementInput input,
  }) async {
    try {
      await _apiGuard.ensureReady();
      final remote = await _remote.createSaleReplacement(
        saleId,
        {
          'number': replacement.number,
          'replacedAt': replacement.replacedAt,
          'notes': replacement.notes,
          'items': input.items
              .map(
                (it) => {
                  'returnedSaleItemId': it.returnedSaleItemId,
                  'quantityReturned': it.quantityReturned,
                  'issuedProductId': it.issuedProductId,
                  'quantityIssued': it.quantityIssued,
                  'unitPriceIssued': it.unitPriceIssued,
                  'reason': it.reason.code,
                },
              )
              .toList(),
        },
      );
      final serverId = remote['serverId'] as String? ?? remote['id']?.toString();
      if (serverId != null) {
        await _local.markReplacementSynced(
          shopId: shopId,
          replacementId: replacement.id,
          serverId: serverId,
        );
      }
    } catch (_) {
      // Offline / erreur : reste pending localement.
    }
  }
}

Future<void> _runWithConcurrency(
  List<Future<void> Function()> jobs, {
  int maxConcurrent = 3,
}) async {
  if (jobs.isEmpty) return;
  final limit = maxConcurrent < 1 ? 1 : maxConcurrent;
  var index = 0;

  Future<void> worker() async {
    while (true) {
      final i = index++;
      if (i >= jobs.length) return;
      await jobs[i]();
    }
  }

  await Future.wait(
    List.generate(limit.clamp(1, jobs.length), (_) => worker()),
  );
}
