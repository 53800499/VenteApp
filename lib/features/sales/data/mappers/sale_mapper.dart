import '../../../../../core/database/app_database.dart' as db;
import '../../domain/entities/sale_entities.dart';

class SaleMapper {
  const SaleMapper._();

  static SaleType saleTypeFromCode(String? code) {
    return code == 'quick' ? SaleType.quick : SaleType.standard;
  }

  static SaleStatus statusFromCode(String? code) {
    return SaleStatusX.fromCode(code);
  }

  static SaleListRow listRowFromRow(
    db.Sale sale, {
    String? customerName,
    String? sellerName,
    String? cashierName,
  }) {
    return SaleListRow(
      id: sale.id,
      receiptNumber: sale.receiptNumber,
      saleType: saleTypeFromCode(sale.saleType),
      totalAmount: sale.totalAmount,
      status: statusFromCode(sale.status),
      createdAt: sale.createdAt,
      customerName: customerName,
      sellerName: sellerName,
      cashierName: cashierName,
      paymentStatus: sale.paymentStatus,
      submittedAt: sale.submittedAt,
      returnReason: sale.returnReason,
    );
  }

  static SaleItem itemFromRow(db.SaleItem row) {
    return SaleItem(
      id: row.id,
      productId: row.productId,
      productName: row.productName,
      quantity: row.quantity.round(),
      unitPrice: row.unitPrice,
      lineTotal: row.lineTotal,
      unitCost: row.unitCost,
      discountAmount: row.discountAmount,
    );
  }

  static Sale saleFromRow({
    required db.Sale sale,
    String? customerName,
    String? createdByName,
    String? assignedCashierName,
    List<SaleItem> items = const [],
  }) {
    return Sale(
      id: sale.id,
      shopId: sale.shopId,
      userId: sale.userId,
      receiptNumber: sale.receiptNumber,
      saleType: saleTypeFromCode(sale.saleType),
      customerId: sale.customerId,
      customerName: customerName,
      subtotal: sale.subtotal,
      discountAmount: sale.discountAmount,
      totalAmount: sale.totalAmount,
      amountPaid: sale.amountPaid,
      amountCash: sale.amountCash,
      amountMomo: sale.amountMomo,
      amountCredit: sale.amountCredit,
      paymentMethod: PaymentMethodX.fromCode(sale.paymentMethod),
      status: statusFromCode(sale.status),
      note: sale.note,
      createdAt: sale.createdAt,
      updatedAt: sale.updatedAt,
      cancelledAt: sale.cancelledAt,
      cancelledByUserId: sale.cancelledByUserId,
      cancelReason: sale.cancelReason,
      createdBy: sale.createdBy ?? sale.userId,
      createdByName: createdByName,
      assignedCashierId: sale.assignedCashierId,
      assignedCashierName: assignedCashierName,
      paymentStatus: sale.paymentStatus,
      submittedAt: sale.submittedAt,
      processingStartedAt: sale.processingStartedAt,
      completedAt: sale.completedAt,
      returnReason: sale.returnReason,
      expiresAt: sale.expiresAt,
      version: sale.version,
      items: items,
    );
  }

  static SaleCustomerOption customerFromRow(db.Customer row) {
    return SaleCustomerOption(
      id: row.id,
      name: row.name,
      phone: row.phone,
    );
  }
}
