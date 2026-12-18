import '../../../../shared/enums/user_role.dart';
import '../../../auth/domain/entities/auth_entities.dart';
import '../entities/sale_entities.dart';
import '../repositories/sale_repository.dart';

class ListSales {
  ListSales(this._repository);

  final SaleRepository _repository;

  Future<List<SaleListRow>> call({
    required AuthSession session,
    SaleListFilters filters = const SaleListFilters(),
  }) {
    return _repository.listSales(
      shopId: session.shop.id,
      filters: filters,
    );
  }
}

class GetSale {
  GetSale(this._repository);

  final SaleRepository _repository;

  Future<Sale> call({
    required AuthSession session,
    required int saleId,
  }) {
    return _repository.getSale(shopId: session.shop.id, saleId: saleId);
  }
}

class ListSaleCustomers {
  ListSaleCustomers(this._repository);

  final SaleRepository _repository;

  Future<List<SaleCustomerOption>> call({
    required AuthSession session,
    String search = '',
  }) {
    return _repository.listCustomers(
      shopId: session.shop.id,
      search: search,
    );
  }
}

class CreateStandardSale {
  CreateStandardSale(this._repository);

  final SaleRepository _repository;

  Future<Sale> call({
    required AuthSession session,
    required CreateStandardSaleInput input,
  }) {
    return _repository.createStandardSale(
      shopId: session.shop.id,
      userId: session.user.id,
      serverShopId: session.shop.apiShopId,
      serverUserId: session.user.apiUserId,
      input: input,
    );
  }
}

class CreateQuickSale {
  CreateQuickSale(this._repository);

  final SaleRepository _repository;

  Future<Sale> call({
    required AuthSession session,
    required CreateQuickSaleInput input,
  }) {
    return _repository.createQuickSale(
      shopId: session.shop.id,
      userId: session.user.id,
      input: input,
    );
  }
}

class DeleteDraftSale {
  DeleteDraftSale(this._repository);

  final SaleRepository _repository;

  Future<void> call({
    required AuthSession session,
    required int saleId,
  }) {
    return _repository.deleteDraftSale(
      shopId: session.shop.id,
      saleId: saleId,
    );
  }
}

class CancelSale {
  CancelSale(this._repository);

  final SaleRepository _repository;

  Future<void> call({
    required AuthSession session,
    required int saleId,
    required String reason,
  }) {
    return _repository.cancelSale(
      shopId: session.shop.id,
      userId: session.user.id,
      saleId: saleId,
      reason: reason,
      isOwner: session.user.role == UserRole.owner,
    );
  }
}

class ConvertQuickSaleToStandard {
  ConvertQuickSaleToStandard(this._repository);

  final SaleRepository _repository;

  Future<Sale> call({
    required AuthSession session,
    required int saleId,
    required ConvertQuickSaleInput input,
  }) {
    return _repository.convertQuickSaleToStandard(
      shopId: session.shop.id,
      userId: session.user.id,
      saleId: saleId,
      input: input,
    );
  }
}

class ListSaleReplacements {
  ListSaleReplacements(this._repository);

  final SaleRepository _repository;

  Future<List<SaleReplacement>> call({
    required AuthSession session,
    required int saleId,
  }) {
    return _repository.listReplacementsForSale(
      shopId: session.shop.id,
      saleId: saleId,
    );
  }
}

class GetSaleReturnedQuantities {
  GetSaleReturnedQuantities(this._repository);

  final SaleRepository _repository;

  Future<Map<int, int>> call({
    required AuthSession session,
    required int saleId,
  }) {
    return _repository.returnedQuantitiesBySaleItem(
      shopId: session.shop.id,
      saleId: saleId,
    );
  }
}

class CreateSaleReplacement {
  CreateSaleReplacement(this._repository);

  final SaleRepository _repository;

  Future<SaleReplacement> call({
    required AuthSession session,
    required CreateSaleReplacementInput input,
  }) {
    return _repository.createSaleReplacement(
      shopId: session.shop.id,
      userId: session.user.id,
      input: input,
    );
  }
}

class CreateDraftSale {
  CreateDraftSale(this._repository);

  final SaleRepository _repository;

  Future<Sale> call({
    required AuthSession session,
    required CreateStandardSaleInput input,
  }) {
    return _repository.createDraftSale(
      shopId: session.shop.id,
      userId: session.user.id,
      input: input,
    );
  }
}

class SubmitSale {
  SubmitSale(this._repository);

  final SaleRepository _repository;

  Future<Sale> call({
    required AuthSession session,
    required int saleId,
  }) {
    return _repository.submitSale(
      shopId: session.shop.id,
      userId: session.user.id,
      saleId: saleId,
    );
  }
}

class UpdatePendingSale {
  UpdatePendingSale(this._repository);

  final SaleRepository _repository;

  Future<Sale> call({
    required AuthSession session,
    required int saleId,
    required CreateStandardSaleInput input,
  }) {
    return _repository.updatePendingSale(
      shopId: session.shop.id,
      userId: session.user.id,
      saleId: saleId,
      input: input,
    );
  }
}

class ListPendingSales {
  ListPendingSales(this._repository);

  final SaleRepository _repository;

  Future<List<SaleListRow>> call({
    required AuthSession session,
  }) {
    return _repository.listPendingSales(
      shopId: session.shop.id,
    );
  }
}

class TakeoverSale {
  TakeoverSale(this._repository);

  final SaleRepository _repository;

  Future<Sale> call({
    required AuthSession session,
    required int saleId,
  }) {
    return _repository.takeoverSale(
      shopId: session.shop.id,
      saleId: saleId,
      cashierId: session.user.id,
    );
  }
}

class ReleaseTakeover {
  ReleaseTakeover(this._repository);

  final SaleRepository _repository;

  Future<Sale> call({
    required AuthSession session,
    required int saleId,
  }) {
    return _repository.releaseTakeover(
      shopId: session.shop.id,
      saleId: saleId,
      cashierId: session.user.id,
    );
  }
}

class ReturnSale {
  ReturnSale(this._repository);

  final SaleRepository _repository;

  Future<Sale> call({
    required AuthSession session,
    required int saleId,
    required String reason,
  }) {
    return _repository.returnSale(
      shopId: session.shop.id,
      saleId: saleId,
      cashierId: session.user.id,
      reason: reason,
    );
  }
}

class CompleteSale {
  CompleteSale(this._repository);

  final SaleRepository _repository;

  Future<Sale> call({
    required AuthSession session,
    required int saleId,
    required PaymentDraft payment,
    String? note,
  }) {
    return _repository.completeSale(
      shopId: session.shop.id,
      saleId: saleId,
      cashierId: session.user.id,
      payment: payment,
      note: note,
    );
  }
}
