import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';

class StoreProvider extends ChangeNotifier {
  List<Product> products = [];
  List<String> categories = [];
  List<HomeSlide> homeSlides = [];
  List<Product> wishlist = [];
  List<ShippingMethod> shippingMethods = [];
  List<Map<String, dynamic>> myOrders = [];

  int featuredCount = 4;
  String? announcementBanner;

  bool loadingProducts = false;
  bool loadingWishlist = false;
  bool loadingOrders = false;

  Future<void> bootstrap({bool isAuthenticated = false}) async {
    await Future.wait([
      fetchProducts(),
      fetchCategories(),
      fetchSystemConfig(),
      fetchShippingMethods(),
      if (isAuthenticated) fetchWishlist(),
      if (isAuthenticated) fetchMyOrders(),
    ]);
  }

  Future<void> fetchProducts() async {
    loadingProducts = true;
    notifyListeners();
    try {
      final data = await ApiService.get('/products', auth: false);
      final list = data is List ? data : (data is Map ? data['products'] : []);
      if (list is List) {
        products = list
            .whereType<Map<String, dynamic>>()
            .map(Product.fromJson)
            .where((p) => p.isPublished)
            .toList();
      }
    } catch (_) {
    } finally {
      loadingProducts = false;
      notifyListeners();
    }
  }

  Future<void> fetchCategories() async {
    try {
      final data = await ApiService.get('/categories', auth: false);
      if (data is List) {
        categories = data
            .map((c) => c is Map ? (c['name'] ?? '').toString() : c.toString())
            .where((s) => s.isNotEmpty)
            .toList();
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> fetchSystemConfig() async {
    try {
      final data = await ApiService.get('/system/config', auth: false);
      if (data is Map<String, dynamic>) {
        featuredCount = int.tryParse((data['featuredProductCount'] ?? 4).toString()) ?? 4;
        announcementBanner = data['announcementBanner']?.toString();
        if (data['homeSlider'] is List) {
          homeSlides = (data['homeSlider'] as List)
              .whereType<Map<String, dynamic>>()
              .map(HomeSlide.fromJson)
              .toList();
        }
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> fetchShippingMethods() async {
    try {
      final data = await ApiService.get('/shipping/active', auth: false);
      if (data is List) {
        shippingMethods = data
            .whereType<Map<String, dynamic>>()
            .map(ShippingMethod.fromJson)
            .toList();
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> fetchWishlist() async {
    loadingWishlist = true;
    notifyListeners();
    try {
      final data = await ApiService.get('/users/wishlist');
      if (data is List) {
        wishlist = data.whereType<Map<String, dynamic>>().map(Product.fromJson).toList();
      }
    } catch (_) {
    } finally {
      loadingWishlist = false;
      notifyListeners();
    }
  }

  bool isWishlisted(String productId) => wishlist.any((p) => p.id == productId);

  Future<bool> toggleWishlist(Product product, {required bool isAuthenticated}) async {
    if (!isAuthenticated) return false;
    try {
      if (isWishlisted(product.id)) {
        await ApiService.delete('/users/wishlist/${product.id}');
        wishlist.removeWhere((p) => p.id == product.id);
      } else {
        await ApiService.post('/users/wishlist', {'productId': product.id});
        wishlist.add(product);
      }
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> fetchMyOrders() async {
    loadingOrders = true;
    notifyListeners();
    try {
      final data = await ApiService.get('/orders/myorders');
      if (data is List) {
        myOrders = data.whereType<Map<String, dynamic>>().toList();
      }
    } catch (_) {
    } finally {
      loadingOrders = false;
      notifyListeners();
    }
  }
}
