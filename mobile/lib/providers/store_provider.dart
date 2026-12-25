import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/env.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/sse_client.dart';

class StoreProvider extends ChangeNotifier {
  List<Product> products = [];
  List<String> categories = [];
  List<HomeSlide> homeSlides = [];
  List<Product> wishlist = [];
  List<ShippingMethod> shippingMethods = [];
  List<Map<String, dynamic>> myOrders = [];
  List<Map<String, dynamic>> notifications = [];
  Map<String, dynamic> aboutPage = {};

  int featuredCount = 4;
  String? announcementBanner;

  bool loadingProducts = false;
  bool loadingWishlist = false;
  bool loadingOrders = false;
  bool loadingNotifications = false;

  SseConnection? _sseConnection;
  bool _sseActive = false;
  void Function(Map<String, dynamic> notification)? onNotificationReceived;
  void Function(String reason)? onForceLogout;

  int get unreadNotificationCount =>
      notifications.where((n) => n['isRead'] != true).length;

  double get freeShippingThreshold {
    final banner = announcementBanner ?? '';
    final match = RegExp(r'\$(\d+(?:\.\d+)?)').firstMatch(banner);
    if (match != null) {
      return double.tryParse(match.group(1) ?? '') ?? 100.0;
    }
    return 100.0;
  }

  Future<void> bootstrap({bool isAuthenticated = false}) async {
    await Future.wait([
      fetchProducts(),
      fetchCategories(),
      fetchSystemConfig(),
      fetchShippingMethods(),
      if (isAuthenticated) fetchWishlist(),
      if (isAuthenticated) fetchMyOrders(),
      if (isAuthenticated) fetchNotifications(),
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
        if (data['aboutPage'] is Map<String, dynamic>) {
          aboutPage = data['aboutPage'] as Map<String, dynamic>;
        }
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

  Future<void> fetchNotifications() async {
    loadingNotifications = true;
    notifyListeners();
    try {
      final data = await ApiService.get('/notifications');
      if (data is List) {
        notifications = data.whereType<Map<String, dynamic>>().toList();
      }
    } catch (_) {
    } finally {
      loadingNotifications = false;
      notifyListeners();
    }
  }

  Future<void> startNotificationSSE() async {
    if (_sseActive) return;
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    if (token == null || token.isEmpty) return;

    _sseActive = true;
    _connectSSE(token);
  }

  Future<void> _connectSSE(String token) async {
    if (!_sseActive) return;
    try {
      _sseConnection?.close();
      _sseConnection = null;
      final url = '${Env.apiUrl}/notifications/stream?token=${Uri.encodeComponent(token)}';
      _sseConnection = await createSseClient().connect(
        url,
        onEvent: (eventName, rawData) {
          try {
            final decoded = jsonDecode(rawData);
            if (decoded is Map<String, dynamic>) {
              if (eventName == 'notification_created') {
                final id = (decoded['_id'] ?? '').toString();
                final exists = id.isNotEmpty &&
                    notifications.any((n) => (n['_id'] ?? '').toString() == id);
                if (!exists) {
                  notifications.insert(0, decoded);
                  notifyListeners();
                  onNotificationReceived?.call(decoded);
                }
              } else if (eventName == 'order_updated') {
                final id = (decoded['_id'] ?? '').toString();
                final idx = myOrders.indexWhere((o) => (o['_id'] ?? '').toString() == id);
                if (idx != -1) {
                  myOrders[idx] = {...myOrders[idx], ...decoded};
                  notifyListeners();
                } else if (id.isNotEmpty) {
                  fetchMyOrders();
                }
              } else if (eventName == 'user_blocked') {
                onForceLogout?.call('Your account has been blocked by an administrator.');
              } else if (eventName == 'user_deleted') {
                onForceLogout?.call('Your account has been removed.');
              }
            }
          } catch (_) {}
        },
        onErrorOrDone: () => _scheduleReconnect(token),
      );
    } catch (_) {
      _scheduleReconnect(token);
    }
  }

  void _scheduleReconnect(String token) {
    _sseConnection?.close();
    _sseConnection = null;
    if (!_sseActive) return;
    Future.delayed(const Duration(seconds: 5), () {
      if (_sseActive) _connectSSE(token);
    });
  }

  void stopNotificationSSE() {
    _sseActive = false;
    _sseConnection?.close();
    _sseConnection = null;
  }

  void clearUserData() {
    wishlist.clear();
    myOrders.clear();
    notifications.clear();
    notifyListeners();
  }

  Future<void> markNotificationRead(String id) async {
    try {
      await ApiService.put('/notifications/$id/read', {});
      final idx = notifications.indexWhere((n) => n['_id'] == id);
      if (idx != -1) {
        notifications[idx] = {...notifications[idx], 'isRead': true};
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> submitReview(String productId, {required double rating, required String comment}) async {
    await ApiService.post('/products/$productId/reviews', {
      'rating': rating,
      'comment': comment.trim(),
    });
    await fetchProducts();
  }
}
