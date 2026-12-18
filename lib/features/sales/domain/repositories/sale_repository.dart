import '../entities/sale_entities.dart';

abstract class SaleRepository {
  Future<List<SaleListRow>> listSales({
    required int shopId,
    SaleListFilters filters = const SaleListFilters(),
  });

  Future<Sale> getSale({
    required int shopId,
    required int saleId,
  });

  Future<List<SaleCustomerOption>> listCustomers({
    required int shopId,
    String search = '',
  });

  Future<Sale> createStandardSale({
    required int shopId,
    required int userId,
    required CreateStandardSaleInput input,
    int? serverShopId,
    int? serverUserId,
  });

  Future<Sale> createQuickSale({
    required int shopId,
    required int userId,
    required CreateQuickSaleInput input,
  });

  Future<Sale> createDraftSale({
    required int shopId,
    required int userId,
    required CreateStandardSaleInput input,
  });

  Future<Sale> submitSale({
    required int shopId,
    required int userId,
    required int saleId,
  });

  Future<Sale> updatePendingSale({
    required int shopId,
    required int userId,
    required int saleId,
    required CreateStandardSaleInput input,
  });

  Future<List<SaleListRow>> listPendingSales({
    required int shopId,
  });

  Future<Sale> takeoverSale({
    required int shopId,
    required int saleId,
    required int cashierId,
  });

  Future<Sale> releaseTakeover({
    required int shopId,
    required int saleId,
    required int cashierId,
  });

  Future<Sale> returnSale({
    required int shopId,
    required int saleId,
    required int cashierId,
    required String reason,
  });

  Future<Sale> completeSale({
    required int shopId,
    required int saleId,
    required int cashierId,
    required PaymentDraft payment,
    String? note,
  });

  Future<void> cancelSale({
    required int shopId,
    required int userId,
    required int saleId,
    required String reason,
    required bool isOwner,
  });

  Future<void> deleteDraftSale({
    required int shopId,
    required int saleId,
  });

  Future<Sale> convertQuickSaleToStandard({
    required int shopId,
    required int userId,
    required int saleId,
    required ConvertQuickSaleInput input,
  });

  Future<void> syncFromRemote({required int shopId, bool force = false});

  Future<List<SaleReplacement>> listReplacementsForSale({
    required int shopId,
    required int saleId,
  });

  Future<Map<int, int>> returnedQuantitiesBySaleItem({
    required int shopId,
    required int saleId,
  });

  Future<SaleReplacement> createSaleReplacement({
    required int shopId,
    required int userId,
    required CreateSaleReplacementInput input,
  });
}
