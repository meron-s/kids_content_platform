import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../data/models/content_product_model.dart';
import '../../data/shop_repository.dart';

class ShopState {
  final List<ContentProductModel> products;
  final List<ContentPurchaseModel> purchases;
  final bool isLoading;
  final bool isCheckingOut;
  final String? error;
  final String? selectedCategory;

  const ShopState({
    this.products = const [],
    this.purchases = const [],
    this.isLoading = false,
    this.isCheckingOut = false,
    this.error,
    this.selectedCategory,
  });

  ShopState copyWith({
    List<ContentProductModel>? products,
    List<ContentPurchaseModel>? purchases,
    bool? isLoading,
    bool? isCheckingOut,
    String? error,
    bool clearError = false,
    String? selectedCategory,
    bool clearCategory = false,
  }) {
    return ShopState(
      products: products ?? this.products,
      purchases: purchases ?? this.purchases,
      isLoading: isLoading ?? this.isLoading,
      isCheckingOut: isCheckingOut ?? this.isCheckingOut,
      error: clearError ? null : (error ?? this.error),
      selectedCategory: clearCategory
          ? null
          : (selectedCategory ?? this.selectedCategory),
    );
  }

  bool isProductPurchased(String productId) {
    return purchases.any((p) => p.productId == productId);
  }

  bool isVideoPurchased(String videoId) {
    return purchases.any((p) => p.product.itemIds.contains(videoId));
  }
}

class ShopNotifier extends StateNotifier<ShopState> {
  final ShopRepository _repository;

  ShopNotifier(this._repository) : super(const ShopState()) {
    init();
  }

  void reset() {
    state = const ShopState();
  }

  Future<void> init() async {
    await Future.wait([
      loadProducts(),
      loadPurchases(),
    ]);
  }

  Future<void> loadProducts({String? productType, String? search}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final list = await _repository.getProducts(
        productType: productType ?? state.selectedCategory,
        search: search,
      );
      state = state.copyWith(products: list, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: ApiException.extractMessage(e),
      );
    }
  }

  Future<void> loadPurchases() async {
    try {
      final purchases = await _repository.getPurchases();
      state = state.copyWith(purchases: purchases);
    } catch (_) {
      // Ignore background purchase retrieval failure
    }
  }

  void filterCategory(String? category) {
    if (category == state.selectedCategory) return;
    state = state.copyWith(
      selectedCategory: category,
      clearCategory: category == null,
    );
    loadProducts(productType: category);
  }

  Future<bool> verifyPin(String pin) async {
    try {
      return await _repository.verifyParentPin(pin);
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>> checkout({
    required String productId,
    required String provider,
    String? parentPin,
    String? returnUrl,
  }) async {
    state = state.copyWith(isCheckingOut: true, clearError: true);
    try {
      final result = await _repository.createCheckout(
        productId: productId,
        provider: provider,
        parentPin: parentPin,
        returnUrl: returnUrl,
      );
      state = state.copyWith(isCheckingOut: false);
      return result;
    } catch (e) {
      state = state.copyWith(
        isCheckingOut: false,
        error: ApiException.extractMessage(e),
      );
      rethrow;
    }
  }

  Future<void> refresh() async {
    await Future.wait([
      loadProducts(productType: state.selectedCategory),
      loadPurchases(),
    ]);
  }
}

final shopProvider = StateNotifierProvider<ShopNotifier, ShopState>((ref) {
  final repo = ref.watch(shopRepositoryProvider);
  return ShopNotifier(repo);
});
