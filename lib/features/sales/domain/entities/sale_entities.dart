import 'package:equatable/equatable.dart';

enum SaleStatus {
  draft,
  pending,
  processing,
  returned,
  completed,
  cancelled,
  partial,
}

extension SaleStatusX on SaleStatus {
  String get code => switch (this) {
        SaleStatus.draft => 'draft',
        SaleStatus.pending => 'pending',
        SaleStatus.processing => 'processing',
        SaleStatus.returned => 'returned',
        SaleStatus.completed => 'completed',
        SaleStatus.cancelled => 'cancelled',
        SaleStatus.partial => 'partial',
      };

  String get label => switch (this) {
        SaleStatus.draft => 'Brouillon',
        SaleStatus.pending => 'En attente caisse',
        SaleStatus.processing => 'En cours d\'encaissement',
        SaleStatus.returned => 'Retournée',
        SaleStatus.completed => 'Finalisée',
        SaleStatus.cancelled => 'Annulée',
        SaleStatus.partial => 'Partielle',
      };

  static SaleStatus fromCode(String? code) {
    return switch (code) {
      'draft' => SaleStatus.draft,
      'pending' => SaleStatus.pending,
      'processing' => SaleStatus.processing,
      'returned' => SaleStatus.returned,
      'cancelled' => SaleStatus.cancelled,
      'partial' => SaleStatus.partial,
      _ => SaleStatus.completed,
    };
  }
}

enum SaleType { standard, quick }

enum PaymentMethod { cash, mtnMomo, moovMoney, credit, mixed }

extension PaymentMethodX on PaymentMethod {
  String get code => switch (this) {
        PaymentMethod.cash => 'cash',
        PaymentMethod.mtnMomo => 'mtn_momo',
        PaymentMethod.moovMoney => 'moov_money',
        PaymentMethod.credit => 'credit',
        PaymentMethod.mixed => 'mixed',
      };

  String get label => switch (this) {
        PaymentMethod.cash => 'Espèces',
        PaymentMethod.mtnMomo => 'MTN MoMo',
        PaymentMethod.moovMoney => 'Moov Money',
        PaymentMethod.credit => 'Crédit',
        PaymentMethod.mixed => 'Mixte',
      };

  static PaymentMethod fromCode(String? code) {
    return switch (code) {
      'mtn_momo' => PaymentMethod.mtnMomo,
      'moov_money' => PaymentMethod.moovMoney,
      'credit' => PaymentMethod.credit,
      'mixed' => PaymentMethod.mixed,
      _ => PaymentMethod.cash,
    };
  }
}

class SaleLineDraft extends Equatable {
  const SaleLineDraft({
    required this.productId,
    required this.quantity,
    required this.unitPrice,
    this.lineDiscountAmount = 0,
    this.allowDeficit = false,
    this.deficitReason,
  });

  final int productId;
  final int quantity;
  final int unitPrice;
  final int lineDiscountAmount;
  final bool allowDeficit;
  final String? deficitReason;

  @override
  List<Object?> get props => [
        productId,
        quantity,
        unitPrice,
        lineDiscountAmount,
        allowDeficit,
        deficitReason,
      ];
}

class PaymentDraft extends Equatable {
  const PaymentDraft({
    required this.method,
    this.amountCash = 0,
    this.amountMomo = 0,
    this.amountCredit = 0,
  });

  final PaymentMethod method;
  final int amountCash;
  final int amountMomo;
  final int amountCredit;

  @override
  List<Object?> get props =>
      [method, amountCash, amountMomo, amountCredit];
}

class SaleItem extends Equatable {
  const SaleItem({
    required this.id,
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
    this.unitCost,
    this.discountAmount = 0,
  });

  final int id;
  final int? productId;
  final String productName;
  final int quantity;
  final int unitPrice;
  final int lineTotal;
  final int? unitCost;
  final int discountAmount;

  @override
  List<Object?> get props =>
      [id, productId, productName, quantity, unitPrice, lineTotal];
}

class Sale extends Equatable {
  const Sale({
    required this.id,
    required this.shopId,
    required this.userId,
    required this.saleType,
    required this.subtotal,
    required this.discountAmount,
    required this.totalAmount,
    required this.amountPaid,
    required this.amountCash,
    required this.amountMomo,
    required this.amountCredit,
    required this.paymentMethod,
    required this.status,
    required this.createdAt,
    this.receiptNumber,
    this.customerId,
    this.customerName,
    this.note,
    this.updatedAt,
    this.cancelledAt,
    this.cancelledByUserId,
    this.cancelReason,
    this.createdBy,
    this.createdByName,
    this.assignedCashierId,
    this.assignedCashierName,
    this.paymentStatus = 'paid',
    this.submittedAt,
    this.processingStartedAt,
    this.completedAt,
    this.returnReason,
    this.expiresAt,
    this.version = 1,
    this.items = const [],
  });

  final int id;
  final int shopId;
  final int userId;
  final String? receiptNumber;
  final SaleType saleType;
  final int? customerId;
  final String? customerName;
  final int subtotal;
  final int discountAmount;
  final int totalAmount;
  final int amountPaid;
  final int amountCash;
  final int amountMomo;
  final int amountCredit;
  final PaymentMethod paymentMethod;
  final SaleStatus status;
  final String? note;
  final int createdAt;
  final int? updatedAt;
  final int? cancelledAt;
  final int? cancelledByUserId;
  final String? cancelReason;
  final int? createdBy;
  final String? createdByName;
  final int? assignedCashierId;
  final String? assignedCashierName;
  final String paymentStatus;
  final int? submittedAt;
  final int? processingStartedAt;
  final int? completedAt;
  final String? returnReason;
  final int? expiresAt;
  final int version;
  final List<SaleItem> items;

  bool get isCancelled => status == SaleStatus.cancelled;
  bool get isDraft => status == SaleStatus.draft;
  bool get isPending => status == SaleStatus.pending;
  bool get isProcessing => status == SaleStatus.processing;
  bool get isReturned => status == SaleStatus.returned;
  bool get isCompleted => status == SaleStatus.completed;

  @override
  List<Object?> get props => [id, receiptNumber, status, totalAmount, createdAt, version];
}

class SaleListRow extends Equatable {
  const SaleListRow({
    required this.id,
    required this.receiptNumber,
    required this.saleType,
    required this.totalAmount,
    required this.status,
    required this.createdAt,
    this.customerName,
    this.sellerName,
    this.cashierName,
    this.paymentStatus,
    this.submittedAt,
    this.returnReason,
  });

  final int id;
  final String? receiptNumber;
  final SaleType saleType;
  final int totalAmount;
  final SaleStatus status;
  final int createdAt;
  final String? customerName;
  final String? sellerName;
  final String? cashierName;
  final String? paymentStatus;
  final int? submittedAt;
  final String? returnReason;

  @override
  List<Object?> get props => [id, receiptNumber, totalAmount, createdAt, status];
}

class SaleCustomerOption extends Equatable {
  const SaleCustomerOption({
    required this.id,
    required this.name,
    this.phone,
  });

  final int id;
  final String name;
  final String? phone;

  @override
  List<Object?> get props => [id, name];
}

class CreateStandardSaleInput extends Equatable {
  const CreateStandardSaleInput({
    required this.items,
    required this.payment,
    this.discountAmount = 0,
    this.customerId,
    this.note,
  });

  final List<SaleLineDraft> items;
  final int discountAmount;
  final int? customerId;
  final PaymentDraft payment;
  final String? note;

  @override
  List<Object?> get props => [items, discountAmount, customerId, payment];
}

class CreateQuickSaleInput extends Equatable {
  const CreateQuickSaleInput({
    required this.totalAmount,
    required this.payment,
    this.note,
  });

  final int totalAmount;
  final PaymentDraft payment;
  final String? note;

  @override
  List<Object?> get props => [totalAmount, payment];
}

/// Contexte UI pour transformer une vente rapide en vente détaillée.
class QuickSaleConversion extends Equatable {
  const QuickSaleConversion({
    required this.saleId,
    required this.targetTotal,
    this.receiptLabel,
  });

  final int saleId;
  final int targetTotal;
  final String? receiptLabel;

  @override
  List<Object?> get props => [saleId, targetTotal, receiptLabel];
}

class ConvertQuickSaleInput extends Equatable {
  const ConvertQuickSaleInput({
    required this.items,
    this.discountAmount = 0,
  });

  final List<SaleLineDraft> items;
  final int discountAmount;

  @override
  List<Object?> get props => [items, discountAmount];
}

class SaleListFilters extends Equatable {
  const SaleListFilters({
    this.search = '',
    this.status,
    this.from,
    this.to,
    this.limit = 50,
  });

  final String search;
  final SaleStatus? status;
  final int? from;
  final int? to;
  final int limit;

  SaleListFilters copyWith({
    String? search,
    bool clearSearch = false,
    SaleStatus? status,
    bool clearStatus = false,
    int? from,
    bool clearFrom = false,
    int? to,
    bool clearTo = false,
    int? limit,
  }) {
    return SaleListFilters(
      search: clearSearch ? '' : (search ?? this.search),
      status: clearStatus ? null : (status ?? this.status),
      from: clearFrom ? null : (from ?? this.from),
      to: clearTo ? null : (to ?? this.to),
      limit: limit ?? this.limit,
    );
  }

  @override
  List<Object?> get props => [search, status, from, to, limit];
}

enum SaleReplacementReason {
  breakage,
  humidity,
  quality,
  wrongItem,
  other;

  String get code => switch (this) {
        SaleReplacementReason.breakage => 'breakage',
        SaleReplacementReason.humidity => 'humidity',
        SaleReplacementReason.quality => 'quality',
        SaleReplacementReason.wrongItem => 'wrong_item',
        SaleReplacementReason.other => 'other',
      };

  String get labelFr => switch (this) {
        SaleReplacementReason.breakage => 'Cassé / déchiré',
        SaleReplacementReason.humidity => 'Humidité',
        SaleReplacementReason.quality => 'Qualité',
        SaleReplacementReason.wrongItem => 'Mauvais article',
        SaleReplacementReason.other => 'Autre',
      };

  static SaleReplacementReason fromCode(String code) {
    for (final r in SaleReplacementReason.values) {
      if (r.code == code) return r;
    }
    return SaleReplacementReason.other;
  }
}

class SaleReplacementItem extends Equatable {
  const SaleReplacementItem({
    required this.id,
    required this.replacementId,
    required this.returnedSaleItemId,
    required this.returnedProductId,
    this.returnedProductName,
    required this.quantityReturned,
    required this.issuedProductId,
    this.issuedProductName,
    required this.quantityIssued,
    required this.unitPriceIssued,
    required this.reason,
  });

  final int id;
  final int replacementId;
  final int returnedSaleItemId;
  final int returnedProductId;
  final String? returnedProductName;
  final int quantityReturned;
  final int issuedProductId;
  final String? issuedProductName;
  final int quantityIssued;
  final int unitPriceIssued;
  final String reason;

  SaleReplacementReason get reasonEnum =>
      SaleReplacementReason.fromCode(reason);

  @override
  List<Object?> get props => [
        id,
        returnedSaleItemId,
        quantityReturned,
        issuedProductId,
        quantityIssued,
        reason,
      ];
}

class SaleReplacement extends Equatable {
  const SaleReplacement({
    required this.id,
    required this.shopId,
    required this.saleId,
    required this.number,
    required this.replacedAt,
    required this.replacedBy,
    this.notes,
    this.items = const [],
  });

  final int id;
  final int shopId;
  final int saleId;
  final String number;
  final int replacedAt;
  final int replacedBy;
  final String? notes;
  final List<SaleReplacementItem> items;

  @override
  List<Object?> get props => [id, saleId, number, replacedAt];
}

class SaleReplacementLineInput extends Equatable {
  const SaleReplacementLineInput({
    required this.returnedSaleItemId,
    required this.quantityReturned,
    required this.issuedProductId,
    required this.quantityIssued,
    required this.unitPriceIssued,
    required this.reason,
  });

  final int returnedSaleItemId;
  final int quantityReturned;
  final int issuedProductId;
  final int quantityIssued;
  final int unitPriceIssued;
  final SaleReplacementReason reason;

  @override
  List<Object?> get props => [
        returnedSaleItemId,
        quantityReturned,
        issuedProductId,
        quantityIssued,
        reason,
      ];
}

class CreateSaleReplacementInput extends Equatable {
  const CreateSaleReplacementInput({
    required this.saleId,
    required this.items,
    this.notes,
  });

  final int saleId;
  final List<SaleReplacementLineInput> items;
  final String? notes;

  @override
  List<Object?> get props => [saleId, items, notes];
}

/// Quantité encore retournable pour une ligne de vente.
int saleItemQuantityReturnable({
  required int soldQuantity,
  required int alreadyReturned,
}) {
  final remaining = soldQuantity - alreadyReturned;
  return remaining < 0 ? 0 : remaining;
}
