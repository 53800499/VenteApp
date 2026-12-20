import '../entities/expense_entities.dart';

/// Critères partagés de filtrage et de tri des dépenses (Desktop & Mobile).
class ExpenseFilterCriteria {
  const ExpenseFilterCriteria({
    this.query = '',
    this.categoryId,
    this.paymentMethod,
    this.status,
    this.sortColumn = 0,
    this.sortAscending = false,
  });

  final String query;
  final int? categoryId;
  final ExpensePaymentMethod? paymentMethod;
  final ExpenseStatus? status;

  /// 0 = Date, 1 = Libellé, 2 = Montant
  final int sortColumn;
  final bool sortAscending;

  bool get hasActiveFilters =>
      query.trim().isNotEmpty ||
      categoryId != null ||
      paymentMethod != null ||
      status != null;

  ExpenseFilterCriteria copyWith({
    String? query,
    int? categoryId,
    bool clearCategoryId = false,
    ExpensePaymentMethod? paymentMethod,
    bool clearPaymentMethod = false,
    ExpenseStatus? status,
    bool clearStatus = false,
    int? sortColumn,
    bool? sortAscending,
  }) {
    return ExpenseFilterCriteria(
      query: query ?? this.query,
      categoryId: clearCategoryId ? null : (categoryId ?? this.categoryId),
      paymentMethod:
          clearPaymentMethod ? null : (paymentMethod ?? this.paymentMethod),
      status: clearStatus ? null : (status ?? this.status),
      sortColumn: sortColumn ?? this.sortColumn,
      sortAscending: sortAscending ?? this.sortAscending,
    );
  }
}

/// Filtre et trie [expenses] selon [criteria] sans muter la liste source.
List<Expense> applyExpenseFilterAndSort(
  List<Expense> expenses,
  ExpenseFilterCriteria criteria,
) {
  Iterable<Expense> result = expenses;

  final query = criteria.query.trim().toLowerCase();
  if (query.isNotEmpty) {
    result = result.where((e) {
      return e.title.toLowerCase().contains(query) ||
          (e.supplier?.toLowerCase().contains(query) ?? false) ||
          (e.invoiceNumber?.toLowerCase().contains(query) ?? false) ||
          (e.description?.toLowerCase().contains(query) ?? false) ||
          (e.categoryName?.toLowerCase().contains(query) ?? false);
    });
  }

  if (criteria.categoryId != null) {
    result = result.where((e) => e.categoryId == criteria.categoryId);
  }

  if (criteria.paymentMethod != null) {
    result = result.where((e) => e.paymentMethod == criteria.paymentMethod);
  }

  if (criteria.status != null) {
    result = result.where((e) => e.status == criteria.status);
  }

  final sorted = List<Expense>.from(result);
  sorted.sort((a, b) {
    int cmp;
    switch (criteria.sortColumn) {
      case 1:
        cmp = a.title.toLowerCase().compareTo(b.title.toLowerCase());
        break;
      case 2:
        cmp = a.amount.compareTo(b.amount);
        break;
      case 0:
      default:
        cmp = a.expenseDate.compareTo(b.expenseDate);
        break;
    }
    return criteria.sortAscending ? cmp : -cmp;
  });

  return sorted;
}
