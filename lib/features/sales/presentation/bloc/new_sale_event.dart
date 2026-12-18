part of 'new_sale_bloc.dart';

sealed class NewSaleEvent extends Equatable {
  const NewSaleEvent();

  @override
  List<Object?> get props => [];
}

final class NewSaleLoadRequested extends NewSaleEvent {
  const NewSaleLoadRequested();
}

final class NewSaleProductAdded extends NewSaleEvent {
  const NewSaleProductAdded(
    this.product, {
    this.quantity = 1,
    this.allowDeficit = false,
    this.deficitReason,
  });

  final SaleProductOption product;
  final int quantity;
  final bool allowDeficit;
  final String? deficitReason;

  @override
  List<Object?> get props => [product, quantity, allowDeficit, deficitReason];
}

final class NewSaleLineQuantityChanged extends NewSaleEvent {
  const NewSaleLineQuantityChanged({
    required this.productId,
    required this.quantity,
    this.allowDeficit = false,
    this.deficitReason,
  });

  final int productId;
  final int quantity;
  final bool allowDeficit;
  final String? deficitReason;

  @override
  List<Object?> get props => [productId, quantity, allowDeficit, deficitReason];
}

final class NewSaleLineRemoved extends NewSaleEvent {
  const NewSaleLineRemoved(this.productId);

  final int productId;

  @override
  List<Object?> get props => [productId];
}

final class NewSalePaymentMethodChanged extends NewSaleEvent {
  const NewSalePaymentMethodChanged(this.method);

  final PaymentMethod method;

  @override
  List<Object?> get props => [method];
}

final class NewSaleCustomerSelected extends NewSaleEvent {
  const NewSaleCustomerSelected(this.customerId);

  final int? customerId;

  @override
  List<Object?> get props => [customerId];
}

final class NewSaleSearchChanged extends NewSaleEvent {
  const NewSaleSearchChanged(this.query);

  final String query;

  @override
  List<Object?> get props => [query];
}

final class NewSaleDiscountChanged extends NewSaleEvent {
  const NewSaleDiscountChanged(this.amount);

  final int amount;

  @override
  List<Object?> get props => [amount];
}

final class NewSaleCashTenderedChanged extends NewSaleEvent {
  const NewSaleCashTenderedChanged(this.amount);

  final int amount;

  @override
  List<Object?> get props => [amount];
}

final class NewSaleMixedAmountsChanged extends NewSaleEvent {
  const NewSaleMixedAmountsChanged({
    this.amountCash,
    this.amountMomo,
    this.amountCredit,
  });

  final int? amountCash;
  final int? amountMomo;
  final int? amountCredit;

  @override
  List<Object?> get props => [amountCash, amountMomo, amountCredit];
}

final class NewSaleCreateCustomerRequested extends NewSaleEvent {
  const NewSaleCreateCustomerRequested({
    required this.name,
    this.phone,
  });

  final String name;
  final String? phone;

  @override
  List<Object?> get props => [name, phone];
}

final class NewSaleErrorDismissed extends NewSaleEvent {
  const NewSaleErrorDismissed();
}

final class NewSaleSubmitRequested extends NewSaleEvent {
  const NewSaleSubmitRequested();
}

final class NewSalePricingTierChanged extends NewSaleEvent {
  const NewSalePricingTierChanged(this.tier);

  final SalePricingTier tier;

  @override
  List<Object?> get props => [tier];
}

final class NewSaleLineUnitPriceChanged extends NewSaleEvent {
  const NewSaleLineUnitPriceChanged({
    required this.productId,
    required this.unitPrice,
  });

  final int productId;
  final int unitPrice;

  @override
  List<Object?> get props => [productId, unitPrice];
}

/// Sauvegarde le brouillon si l'utilisateur quitte sans valider la vente.
final class NewSaleDraftAbandonRequested extends NewSaleEvent {
  const NewSaleDraftAbandonRequested();
}

/// Enregistre la vente sous forme de brouillon sans impacter le stock
final class NewSaleSaveDraftRequested extends NewSaleEvent {
  const NewSaleSaveDraftRequested({this.note});
  final String? note;

  @override
  List<Object?> get props => [note];
}

/// Enregistre et transmet la vente à la caisse (réserve le stock)
final class NewSaleTransmitToCashRequested extends NewSaleEvent {
  const NewSaleTransmitToCashRequested({this.note});
  final String? note;

  @override
  List<Object?> get props => [note];
}

/// Met à jour une vente existante en statut pending
final class NewSaleUpdatePendingRequested extends NewSaleEvent {
  const NewSaleUpdatePendingRequested({required this.saleId, this.note});
  final int saleId;
  final String? note;

  @override
  List<Object?> get props => [saleId, note];
}
