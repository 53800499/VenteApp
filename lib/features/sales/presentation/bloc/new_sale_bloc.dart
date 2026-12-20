import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/exception_mapper.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/utils/commerce_shop_scope.dart';
import '../../../../shared/enums/permission.dart';
import '../../../../shared/guards/permission_guard.dart';
import '../../../../core/storage/form_draft_storage.dart';
import '../../../auth/domain/entities/auth_entities.dart';
import '../../../customers/domain/entities/customer_entities.dart';
import '../../../customers/domain/usecases/customer_usecases.dart';
import '../../../inventory/domain/entities/inventory_entities.dart';
import '../../../inventory/domain/usecases/inventory_usecases.dart';
import '../../../settings/data/datasources/local/settings_local_datasource.dart';
import '../../data/datasources/local/customer_product_price_local_datasource.dart';
import '../../domain/entities/sale_entities.dart';
import '../../domain/entities/sale_pricing_entities.dart';
import '../../domain/usecases/sale_usecases.dart';
import '../../../cash_sessions/domain/usecases/cash_session_usecases.dart';
import '../../../calculators/presentation/models/calculation_intent.dart';

part 'new_sale_event.dart';
part 'new_sale_state.dart';

class NewSaleBloc extends Bloc<NewSaleEvent, NewSaleState> {
  NewSaleBloc({
    required ListProducts listProducts,
    required ListSaleCustomers listCustomers,
    required CreateStandardSale createStandardSale,
    required CreateCustomer createCustomer,
    required AuthSession session,
    required SettingsLocalDatasource settingsLocal,
    required CustomerProductPriceLocalDatasource customerPrices,
    ConvertQuickSaleToStandard? convertQuickSale,
    QuickSaleConversion? conversion,
    CalculationIntent? calculationIntent,
    FindOpenCashSession? findOpenCashSession,
    FormDraftStorage? formDraftStorage,
    CreateDraftSale? createDraftSale,
    SubmitSale? submitSale,
    UpdatePendingSale? updatePendingSale,
  })  : _listProducts = listProducts,
        _listCustomers = listCustomers,
        _createStandardSale = createStandardSale,
        _createDraftSale = createDraftSale,
        _submitSale = submitSale,
        _updatePendingSale = updatePendingSale,
        _createCustomer = createCustomer,
        _settingsLocal = settingsLocal,
        _customerPrices = customerPrices,
        _convertQuickSale = convertQuickSale,
        _conversion = conversion,
        _calculationIntent = calculationIntent,
        _findOpenCashSession = findOpenCashSession,
        _formDrafts = formDraftStorage,
        _session = session,
        super(const NewSaleState()) {
    on<NewSaleLoadRequested>(_onLoad);
    on<NewSaleProductAdded>(_onProductAdded);
    on<NewSaleLineQuantityChanged>(_onQuantityChanged);
    on<NewSaleLineRemoved>(_onLineRemoved);
    on<NewSaleLineUnitPriceChanged>(_onLineUnitPriceChanged);
    on<NewSalePricingTierChanged>(_onPricingTierChanged);
    on<NewSalePaymentMethodChanged>(_onPaymentChanged);
    on<NewSaleCustomerSelected>(_onCustomerSelected);
    on<NewSaleSearchChanged>(_onSearchChanged);
    on<NewSaleMixedAmountsChanged>(_onMixedAmountsChanged);
    on<NewSaleDiscountChanged>(_onDiscountChanged);
    on<NewSaleCashTenderedChanged>(_onCashTenderedChanged);
    on<NewSaleCreateCustomerRequested>(_onCreateCustomer);
    on<NewSaleErrorDismissed>(_onErrorDismissed);
    on<NewSaleSubmitRequested>(_onSubmit);
    on<NewSaleSaveDraftRequested>(_onSaveDraft);
    on<NewSaleTransmitToCashRequested>(_onTransmitToCash);
    on<NewSaleUpdatePendingRequested>(_onUpdatePending);
    on<NewSaleDraftAbandonRequested>(_onDraftAbandon);
  }

  final ListProducts _listProducts;
  final ListSaleCustomers _listCustomers;
  final CreateStandardSale _createStandardSale;
  final CreateDraftSale? _createDraftSale;
  final SubmitSale? _submitSale;
  final UpdatePendingSale? _updatePendingSale;
  final CreateCustomer _createCustomer;
  final SettingsLocalDatasource _settingsLocal;
  final CustomerProductPriceLocalDatasource _customerPrices;
  final ConvertQuickSaleToStandard? _convertQuickSale;
  final QuickSaleConversion? _conversion;
  CalculationIntent? _calculationIntent;
  final FindOpenCashSession? _findOpenCashSession;
  final FormDraftStorage? _formDrafts;
  final AuthSession _session;

  AuthSession get session => _session;

  bool get isConversion => _conversion != null;

  Future<void> _onLoad(
    NewSaleLoadRequested event,
    Emitter<NewSaleState> emit,
  ) async {
    emit(state.copyWith(status: NewSaleStatus.loading, clearError: true));
    try {
      final config =
          await _settingsLocal.loadConfiguration(_session.shop.id);
      final products = await _loadProducts();
      var customers = const <SaleCustomerOption>[];
      try {
        customers = await _listCustomers(session: _session);
      } on Object {
        // Clients optionnels pour une vente espèces.
      }

      var cashSessionOpen = true;
      if (_findOpenCashSession != null) {
        final open = await _findOpenCashSession(session: _session);
        cashSessionOpen = open != null;
      }

      emit(
        await _mergeDraft(
          NewSaleState(
            status: NewSaleStatus.ready,
            products: products
              .map(
                (p) => SaleProductOption(
                  id: p.id,
                  name: p.name,
                  sku: p.sku,
                  priceSell: p.priceSell,
                  priceSemiWholesale: p.priceSemiWholesale,
                  priceWholesale: p.priceWholesale,
                  quantityInStock: p.quantityInStock,
                ),
              )
              .toList(),
          customers: customers,
          cart: state.cart,
          paymentMethod: state.paymentMethod,
          selectedCustomerId: state.selectedCustomerId,
          mixedAmountCash: state.mixedAmountCash,
          mixedAmountMomo: state.mixedAmountMomo,
          mixedAmountCredit: state.mixedAmountCredit,
          searchQuery: state.searchQuery,
          pricingTiersEnabled: config.commerce.pricingTiersEnabled,
          selectedPricingTier: state.selectedPricingTier,
          canOverridePrice: PermissionGuard.can(
            _session.user.permissions,
            Permission.salesPriceOverride,
          ),
          cashSessionOpen: cashSessionOpen,
          negativeStockMode: config.commerce.negativeStockMode,
          allowCreditSales: config.commerce.allowCreditSales,
          confirmBeforeValidation: config.commerce.confirmBeforeValidation,
          autoPrintReceipt: config.commerce.autoPrintReceipt,
        ),
        ),
      );
      _applyCalculationIntent(emit);
    } on Failure catch (error) {
      emit(
        state.copyWith(
          status: NewSaleStatus.failure,
          errorMessage: friendlyErrorMessage(error),
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: NewSaleStatus.failure,
          errorMessage: 'Impossible de charger les produits.',
        ),
      );
    }
  }

  Future<List<Product>> _loadProducts() async {
    const filters = ProductListFilters();
    final shopIds = CommerceShopScope.candidateLocalShopIds(_session);
    for (final shopId in shopIds) {
      final list = await _listProducts(shopId: shopId, filters: filters);
      if (list.isNotEmpty) return list;
    }
    return _listProducts(shopId: _session.shop.id, filters: filters);
  }

  int _resolveUnitPrice(SaleProductOption product) {
    final remembered = state.customerRememberedPrices[product.id];
    if (state.selectedCustomerId != null &&
        remembered != null &&
        remembered > 0) {
      return remembered;
    }
    return product.catalogPrice(state.selectedPricingTier);
  }

  bool _usesRememberedPrice(SaleProductOption product, int unitPrice) {
    final remembered = state.customerRememberedPrices[product.id];
    return state.selectedCustomerId != null &&
        remembered != null &&
        remembered > 0 &&
        unitPrice == remembered;
  }

  CartLine _buildCartLine({
    required SaleProductOption product,
    required int quantity,
    int? unitPrice,
    bool isManualPrice = false,
    String? deficitReason,
  }) {
    final resolved = unitPrice ?? _resolveUnitPrice(product);
    final catalog = product.catalogPrice(state.selectedPricingTier);
    return CartLine(
      productId: product.id,
      productName: product.name,
      catalogUnitPrice: catalog,
      unitPrice: resolved,
      quantity: quantity,
      stockAvailable: product.quantityInStock,
      isManualPrice: isManualPrice,
      usedRememberedPrice:
          _usesRememberedPrice(product, resolved) && !isManualPrice,
      deficitReason: deficitReason,
    );
  }

  Future<Map<int, int>> _loadRememberedPrices(int? customerId) async {
    if (customerId == null) return {};
    final productIds = state.products.map((p) => p.id);
    if (productIds.isEmpty) return {};
    return _customerPrices.loadForCustomer(
      shopId: _session.shop.id,
      customerId: customerId,
      productIds: productIds,
    );
  }

  List<CartLine> _refreshCartPrices({
    required List<CartLine> cart,
    required SalePricingTier tier,
    required Map<int, int> remembered,
  }) {
    final productsById = {for (final p in state.products) p.id: p};
    return cart.map((line) {
      if (line.isManualPrice) return line;
      final product = productsById[line.productId];
      if (product == null) return line;

      final rememberedPrice = remembered[product.id];
      final unitPrice = state.selectedCustomerId != null &&
              rememberedPrice != null &&
              rememberedPrice > 0
          ? rememberedPrice
          : product.catalogPrice(tier);

      return line.copyWith(
        catalogUnitPrice: product.catalogPrice(tier),
        unitPrice: unitPrice,
        usedRememberedPrice: state.selectedCustomerId != null &&
            rememberedPrice != null &&
            rememberedPrice > 0 &&
            unitPrice == rememberedPrice,
      );
    }).toList();
  }

  void _onSearchChanged(
    NewSaleSearchChanged event,
    Emitter<NewSaleState> emit,
  ) {
    emit(state.copyWith(searchQuery: event.query));
  }

  void _onProductAdded(
    NewSaleProductAdded event,
    Emitter<NewSaleState> emit,
  ) {
    final isAllowed = state.negativeStockMode == 'allowed';
    final effectiveAllowDeficit = event.allowDeficit || isAllowed;
    final stock = event.product.quantityInStock;
    if (stock <= 0 && !effectiveAllowDeficit) return;

    final addQty = effectiveAllowDeficit
        ? event.quantity
        : (stock > 0 ? event.quantity.clamp(1, stock) : event.quantity);
    final existing = state.cart.indexWhere(
      (l) => l.productId == event.product.id,
    );
    if (existing >= 0) {
      final line = state.cart[existing];
      final newQty = effectiveAllowDeficit
          ? line.quantity + addQty
          : (line.stockAvailable > 0
              ? (line.quantity + addQty).clamp(1, line.stockAvailable)
              : line.quantity + addQty);
      if (newQty == line.quantity) return;
      final updated = List<CartLine>.from(state.cart);
      updated[existing] = line.copyWith(
        quantity: newQty,
        deficitReason: event.deficitReason ?? line.deficitReason,
      );
      emit(state.copyWith(cart: updated, clearError: true));
      return;
    }

    emit(
      state.copyWith(
        cart: [
          ...state.cart,
          _buildCartLine(
            product: event.product,
            quantity: addQty,
            deficitReason: event.deficitReason,
          ),
        ],
        clearError: true,
      ),
    );
  }

  void _applyCalculationIntent(Emitter<NewSaleState> emit) {
    final intent = _calculationIntent;
    if (intent == null) return;
    _calculationIntent = null;

    SaleProductOption? product;
    for (final p in state.products) {
      if (p.id == intent.productId) {
        product = p;
        break;
      }
    }
    if (product == null) {
      emit(
        state.copyWith(
          errorMessage:
              'Produit « ${intent.productName} » introuvable dans le catalogue.',
        ),
      );
      return;
    }
    if (product.quantityInStock <= 0) {
      emit(
        state.copyWith(
          errorMessage:
              'Stock insuffisant pour « ${product.name} ». Réapprovisionnez avant de vendre.',
        ),
      );
      return;
    }

    final qty = intent.saleQuantity.clamp(1, product.quantityInStock);
    emit(
      state.copyWith(
        cart: [
          ...state.cart.where((l) => l.productId != product!.id),
          _buildCartLine(product: product, quantity: qty),
        ],
        clearError: true,
      ),
    );
  }

  void _onQuantityChanged(
    NewSaleLineQuantityChanged event,
    Emitter<NewSaleState> emit,
  ) {
    if (event.quantity <= 0) {
      add(NewSaleLineRemoved(event.productId));
      return;
    }
    final isAllowed = state.negativeStockMode == 'allowed';
    final effectiveAllowDeficit = event.allowDeficit || isAllowed;
    final updated = state.cart.map((line) {
      if (line.productId != event.productId) return line;
      final qty = effectiveAllowDeficit
          ? event.quantity
          : (line.stockAvailable > 0
              ? event.quantity.clamp(1, line.stockAvailable)
              : event.quantity);
      return line.copyWith(
        quantity: qty,
        deficitReason: event.deficitReason ?? line.deficitReason,
      );
    }).toList();
    emit(state.copyWith(cart: updated));
  }

  void _onLineUnitPriceChanged(
    NewSaleLineUnitPriceChanged event,
    Emitter<NewSaleState> emit,
  ) {
    if (!state.canOverridePrice || event.unitPrice <= 0) return;
    final updated = state.cart.map((line) {
      if (line.productId != event.productId) return line;
      return line.copyWith(
        unitPrice: event.unitPrice,
        isManualPrice: true,
        usedRememberedPrice: false,
      );
    }).toList();
    emit(state.copyWith(cart: updated, clearError: true));
  }

  Future<void> _onPricingTierChanged(
    NewSalePricingTierChanged event,
    Emitter<NewSaleState> emit,
  ) async {
    emit(
      state.copyWith(
        selectedPricingTier: event.tier,
        cart: _refreshCartPrices(
          cart: state.cart,
          tier: event.tier,
          remembered: state.customerRememberedPrices,
        ),
        clearError: true,
      ),
    );
  }

  void _onLineRemoved(
    NewSaleLineRemoved event,
    Emitter<NewSaleState> emit,
  ) {
    emit(
      state.copyWith(
        cart: state.cart
            .where((line) => line.productId != event.productId)
            .toList(),
      ),
    );
  }

  void _onPaymentChanged(
    NewSalePaymentMethodChanged event,
    Emitter<NewSaleState> emit,
  ) {
    final total = state.netTotal;
    emit(
      state.copyWith(
        paymentMethod: event.method,
        clearCustomer: event.method != PaymentMethod.credit &&
            event.method != PaymentMethod.mixed,
        mixedAmountCash: event.method == PaymentMethod.mixed ? total : 0,
        mixedAmountMomo: 0,
        mixedAmountCredit: 0,
        clearRememberedPrices:
            event.method != PaymentMethod.credit &&
            event.method != PaymentMethod.mixed,
        clearError: true,
      ),
    );
  }

  void _onDiscountChanged(
    NewSaleDiscountChanged event,
    Emitter<NewSaleState> emit,
  ) {
    final amount = event.amount < 0 ? 0 : event.amount;
    emit(state.copyWith(discountAmount: amount, clearError: true));
  }

  void _onCashTenderedChanged(
    NewSaleCashTenderedChanged event,
    Emitter<NewSaleState> emit,
  ) {
    final amount = event.amount < 0 ? 0 : event.amount;
    emit(state.copyWith(cashTendered: amount, clearError: true));
  }

  void _onMixedAmountsChanged(
    NewSaleMixedAmountsChanged event,
    Emitter<NewSaleState> emit,
  ) {
    emit(
      state.copyWith(
        mixedAmountCash: event.amountCash ?? state.mixedAmountCash,
        mixedAmountMomo: event.amountMomo ?? state.mixedAmountMomo,
        mixedAmountCredit: event.amountCredit ?? state.mixedAmountCredit,
        clearError: true,
      ),
    );
  }

  Future<void> _onCustomerSelected(
    NewSaleCustomerSelected event,
    Emitter<NewSaleState> emit,
  ) async {
    if (event.customerId == null) {
      emit(
        state.copyWith(
          clearCustomer: true,
          clearRememberedPrices: true,
          cart: _refreshCartPrices(
            cart: state.cart,
            tier: state.selectedPricingTier,
            remembered: const {},
          ),
          clearError: true,
        ),
      );
      return;
    }

    final remembered = await _loadRememberedPrices(event.customerId);
    emit(
      state.copyWith(
        selectedCustomerId: event.customerId,
        customerRememberedPrices: remembered,
        cart: _refreshCartPrices(
          cart: state.cart,
          tier: state.selectedPricingTier,
          remembered: remembered,
        ),
        clearError: true,
        clearRememberedPrices: event.customerId == null,
      ),
    );
  }

  void _onErrorDismissed(
    NewSaleErrorDismissed event,
    Emitter<NewSaleState> emit,
  ) {
    emit(state.copyWith(clearError: true));
  }

  Future<void> _onCreateCustomer(
    NewSaleCreateCustomerRequested event,
    Emitter<NewSaleState> emit,
  ) async {
    emit(state.copyWith(creatingCustomer: true, clearError: true));
    try {
      final customer = await _createCustomer(
        session: _session,
        input: CreateCustomerInput(
          name: event.name,
          phone: event.phone,
        ),
      );
      final customers = await _listCustomers(session: _session);
      final remembered = await _loadRememberedPrices(customer.id);
      emit(
        state.copyWith(
          creatingCustomer: false,
          customers: customers,
          selectedCustomerId: customer.id,
          customerRememberedPrices: remembered,
          cart: _refreshCartPrices(
            cart: state.cart,
            tier: state.selectedPricingTier,
            remembered: remembered,
          ),
        ),
      );
    } on Failure catch (e) {
      emit(
        state.copyWith(
          creatingCustomer: false,
          errorMessage: friendlyErrorMessage(e),
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          creatingCustomer: false,
          errorMessage: 'Impossible de créer le client.',
        ),
      );
    }
  }

  Future<void> _onSubmit(
    NewSaleSubmitRequested event,
    Emitter<NewSaleState> emit,
  ) async {
    if (state.cart.isEmpty) {
      emit(
        state.copyWith(
          errorMessage: 'Ajoutez au moins un produit au panier.',
        ),
      );
      return;
    }

    if (state.needsCustomer && state.selectedCustomerId == null) {
      emit(
        state.copyWith(
          errorMessage: 'Sélectionnez ou créez un client pour le crédit.',
        ),
      );
      return;
    }

    if (state.negativeStockMode == 'forbidden' &&
        state.cart.any((l) => l.hasDeficit)) {
      emit(
        state.copyWith(
          errorMessage:
              'Certains produits sont en rupture de stock. La vente en déficit est interdite.',
        ),
      );
      return;
    }

    emit(state.copyWith(status: NewSaleStatus.submitting, clearError: true));

    try {
      if (!state.cashSessionOpen) {
        throw const CashSessionRequiredFailure();
      }

      final conversion = _conversion;
      if (conversion != null) {
        if (_convertQuickSale == null) {
          throw const ValidationFailure('Conversion indisponible.');
        }
        if (state.subtotal != conversion.targetTotal) {
          throw ValidationFailure(
            'Le panier doit totaliser exactement '
            '${conversion.targetTotal} FCFA.',
          );
        }

        final sale = await _convertQuickSale(
          session: _session,
          saleId: conversion.saleId,
          input: ConvertQuickSaleInput(
            items: state.cart
                .map(
                  (line) => SaleLineDraft(
                    productId: line.productId,
                    quantity: line.quantity,
                    unitPrice: line.unitPrice,
                    allowDeficit: line.hasDeficit || state.negativeStockMode == 'allowed',
                    deficitReason: line.deficitReason,
                  ),
                )
                .toList(),
          ),
        );

        emit(
          state.copyWith(
            status: NewSaleStatus.success,
            createdSale: sale,
            cart: const [],
          ),
        );
        return;
      }

      final total = state.netTotal;
      final payment = _buildPayment(total);
      final customerId = state.selectedCustomerId;

      final sale = await _createStandardSale(
        session: _session,
        input: CreateStandardSaleInput(
          items: state.cart
              .map(
                (line) => SaleLineDraft(
                  productId: line.productId,
                  quantity: line.quantity,
                  unitPrice: line.unitPrice,
                  allowDeficit: line.hasDeficit || state.negativeStockMode == 'allowed',
                  deficitReason: line.deficitReason,
                ),
              )
              .toList(),
          payment: payment,
          discountAmount: state.discountAmount,
          customerId: customerId,
        ),
      );

      if (customerId != null) {
        final lines = state.cart
            .map(
              (line) => (
                productId: line.productId,
                unitPrice: line.unitPrice,
              ),
            )
            .toList();
        unawaited(
          _customerPrices.saveAfterSale(
            shopId: _session.shop.id,
            customerId: customerId,
            lines: lines,
          ),
        );
      }

      emit(
        state.copyWith(
          status: NewSaleStatus.success,
          createdSale: sale,
          cart: const [],
        ),
      );
    } on Failure catch (e) {
      final next = state.copyWith(
        status: NewSaleStatus.ready,
        errorMessage: friendlyErrorMessage(e),
      );
      emit(next);
      unawaited(_persistDraft(next));
    } catch (_) {
      final next = state.copyWith(
        status: NewSaleStatus.ready,
        errorMessage: 'Échec de l\'enregistrement de la vente.',
      );
      emit(next);
      unawaited(_persistDraft(next));
    }
  }

  Future<void> _onSaveDraft(
    NewSaleSaveDraftRequested event,
    Emitter<NewSaleState> emit,
  ) async {
    if (state.cart.isEmpty) {
      emit(state.copyWith(errorMessage: 'Ajoutez au moins un produit au panier.'));
      return;
    }
    emit(state.copyWith(status: NewSaleStatus.submitting, clearError: true));

    try {
      final input = CreateStandardSaleInput(
        items: state.cart
            .map(
              (line) => SaleLineDraft(
                productId: line.productId,
                quantity: line.quantity,
                unitPrice: line.unitPrice,
                allowDeficit: false,
              ),
            )
            .toList(),
        payment: const PaymentDraft(method: PaymentMethod.cash),
        discountAmount: state.discountAmount,
        customerId: state.selectedCustomerId,
        note: event.note,
      );

      final draftCreator = _createDraftSale;
      if (draftCreator == null) {
        throw StateError('Service de création de brouillon non disponible.');
      }

      final sale = await draftCreator(session: _session, input: input);
      unawaited(_clearDraft());

      emit(
        state.copyWith(
          status: NewSaleStatus.success,
          createdSale: sale,
          cart: const [],
        ),
      );
    } on Failure catch (e) {
      emit(state.copyWith(status: NewSaleStatus.ready, errorMessage: friendlyErrorMessage(e)));
    } catch (e) {
      emit(state.copyWith(status: NewSaleStatus.ready, errorMessage: e.toString()));
    }
  }

  Future<void> _onTransmitToCash(
    NewSaleTransmitToCashRequested event,
    Emitter<NewSaleState> emit,
  ) async {
    if (state.cart.isEmpty) {
      emit(state.copyWith(errorMessage: 'Ajoutez au moins un produit au panier.'));
      return;
    }
    emit(state.copyWith(status: NewSaleStatus.submitting, clearError: true));

    try {
      final input = CreateStandardSaleInput(
        items: state.cart
            .map(
              (line) => SaleLineDraft(
                productId: line.productId,
                quantity: line.quantity,
                unitPrice: line.unitPrice,
                allowDeficit: false,
              ),
            )
            .toList(),
        payment: const PaymentDraft(method: PaymentMethod.cash),
        discountAmount: state.discountAmount,
        customerId: state.selectedCustomerId,
        note: event.note,
      );

      final draftCreator = _createDraftSale;
      final submitter = _submitSale;
      if (draftCreator == null || submitter == null) {
        throw StateError('Service de transmission à la caisse non disponible.');
      }

      final draft = await draftCreator(session: _session, input: input);
      final pendingSale = await submitter(session: _session, saleId: draft.id);
      unawaited(_clearDraft());

      emit(
        state.copyWith(
          status: NewSaleStatus.success,
          createdSale: pendingSale,
          cart: const [],
        ),
      );
    } on Failure catch (e) {
      emit(state.copyWith(status: NewSaleStatus.ready, errorMessage: friendlyErrorMessage(e)));
    } catch (e) {
      emit(state.copyWith(status: NewSaleStatus.ready, errorMessage: e.toString()));
    }
  }

  Future<void> _onUpdatePending(
    NewSaleUpdatePendingRequested event,
    Emitter<NewSaleState> emit,
  ) async {
    if (state.cart.isEmpty) {
      emit(state.copyWith(errorMessage: 'Ajoutez au moins un produit au panier.'));
      return;
    }
    emit(state.copyWith(status: NewSaleStatus.submitting, clearError: true));

    try {
      final input = CreateStandardSaleInput(
        items: state.cart
            .map(
              (line) => SaleLineDraft(
                productId: line.productId,
                quantity: line.quantity,
                unitPrice: line.unitPrice,
                allowDeficit: false,
              ),
            )
            .toList(),
        payment: const PaymentDraft(method: PaymentMethod.cash),
        discountAmount: state.discountAmount,
        customerId: state.selectedCustomerId,
        note: event.note,
      );

      final updater = _updatePendingSale;
      if (updater == null) {
        throw StateError('Service de mise à jour non disponible.');
      }

      final updatedSale = await updater(session: _session, saleId: event.saleId, input: input);
      unawaited(_clearDraft());

      emit(
        state.copyWith(
          status: NewSaleStatus.success,
          createdSale: updatedSale,
          cart: const [],
        ),
      );
    } on Failure catch (e) {
      emit(state.copyWith(status: NewSaleStatus.ready, errorMessage: friendlyErrorMessage(e)));
    } catch (e) {
      emit(state.copyWith(status: NewSaleStatus.ready, errorMessage: e.toString()));
    }
  }

  Future<void> _onDraftAbandon(
    NewSaleDraftAbandonRequested event,
    Emitter<NewSaleState> emit,
  ) async {
    if (isConversion || state.status == NewSaleStatus.success) return;
    await _persistDraft(state);
  }

  PaymentDraft _buildPayment(int total) {
    return switch (state.paymentMethod) {
      PaymentMethod.cash => PaymentDraft(
          method: PaymentMethod.cash,
          amountCash: total,
        ),
      PaymentMethod.mtnMomo => PaymentDraft(
          method: PaymentMethod.mtnMomo,
          amountMomo: total,
        ),
      PaymentMethod.moovMoney => PaymentDraft(
          method: PaymentMethod.moovMoney,
          amountMomo: total,
        ),
      PaymentMethod.credit => PaymentDraft(
          method: PaymentMethod.credit,
          amountCredit: total,
        ),
      PaymentMethod.mixed => PaymentDraft(
          method: PaymentMethod.mixed,
          amountCash: state.mixedAmountCash,
          amountMomo: state.mixedAmountMomo,
          amountCredit: state.mixedAmountCredit,
        ),
    };
  }

  @override
  void onChange(Change<NewSaleState> change) {
    super.onChange(change);
    final drafts = _formDrafts;
    if (drafts == null || isConversion) return;

    if (change.nextState.status == NewSaleStatus.success) {
      unawaited(drafts.clear(FormDraftStorage.saleKey(_session.shop.id)));
    }
  }

  Future<NewSaleState> _mergeDraft(NewSaleState base) async {
    final drafts = _formDrafts;
    if (drafts == null || isConversion) return base;

    final draft = await drafts.read(FormDraftStorage.saleKey(_session.shop.id));
    if (draft == null) return base;

    final rawCart = draft['cart'];
    if (rawCart is! List || rawCart.isEmpty) return base;

    final cart = <CartLine>[];
    for (final item in rawCart) {
      if (item is! Map) continue;
      cart.add(
        CartLine(
          productId: item['productId'] as int? ?? 0,
          productName: item['productName'] as String? ?? '',
          catalogUnitPrice: item['catalogUnitPrice'] as int? ?? 0,
          unitPrice: item['unitPrice'] as int? ?? 0,
          quantity: item['quantity'] as int? ?? 1,
          stockAvailable: item['stockAvailable'] as int? ?? 0,
          isManualPrice: item['isManualPrice'] as bool? ?? false,
          usedRememberedPrice: item['usedRememberedPrice'] as bool? ?? false,
        ),
      );
    }
    if (cart.isEmpty) return base;

    final paymentName = draft['paymentMethod'] as String?;
    final paymentMethod = PaymentMethod.values
        .where((m) => m.name == paymentName)
        .firstOrNull;

    final tierName = draft['selectedPricingTier'] as String?;
    final tier = SalePricingTier.values
        .where((t) => t.name == tierName)
        .firstOrNull;

    return base.copyWith(
      cart: cart,
      paymentMethod: paymentMethod ?? base.paymentMethod,
      selectedCustomerId: draft['selectedCustomerId'] as int?,
      mixedAmountCash: draft['mixedAmountCash'] as int? ?? base.mixedAmountCash,
      mixedAmountMomo: draft['mixedAmountMomo'] as int? ?? base.mixedAmountMomo,
      mixedAmountCredit:
          draft['mixedAmountCredit'] as int? ?? base.mixedAmountCredit,
      discountAmount: draft['discountAmount'] as int? ?? base.discountAmount,
      cashTendered: draft['cashTendered'] as int? ?? base.cashTendered,
      searchQuery: draft['searchQuery'] as String? ?? base.searchQuery,
      selectedPricingTier: tier ?? base.selectedPricingTier,
    );
  }

  Future<void> _clearDraft() async {
    final drafts = _formDrafts;
    if (drafts == null) return;
    await drafts.clear(FormDraftStorage.saleKey(_session.shop.id));
  }

  Future<void> _persistDraft(NewSaleState next) async {
    final drafts = _formDrafts;
    if (drafts == null || isConversion) return;

    final key = FormDraftStorage.saleKey(_session.shop.id);
    if (next.cart.isEmpty &&
        next.searchQuery.isEmpty &&
        next.selectedCustomerId == null) {
      await drafts.clear(key);
      return;
    }

    await drafts.save(key, {
      'cart': next.cart
          .map(
            (line) => {
              'productId': line.productId,
              'productName': line.productName,
              'catalogUnitPrice': line.catalogUnitPrice,
              'unitPrice': line.unitPrice,
              'quantity': line.quantity,
              'stockAvailable': line.stockAvailable,
              'isManualPrice': line.isManualPrice,
              'usedRememberedPrice': line.usedRememberedPrice,
            },
          )
          .toList(),
      'paymentMethod': next.paymentMethod.name,
      'selectedCustomerId': next.selectedCustomerId,
      'mixedAmountCash': next.mixedAmountCash,
      'mixedAmountMomo': next.mixedAmountMomo,
      'mixedAmountCredit': next.mixedAmountCredit,
      'discountAmount': next.discountAmount,
      'cashTendered': next.cashTendered,
      'searchQuery': next.searchQuery,
      'selectedPricingTier': next.selectedPricingTier.name,
    });
  }
}
