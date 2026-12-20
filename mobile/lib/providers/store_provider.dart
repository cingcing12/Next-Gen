import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/env.dart';
import '../models/models.dart';
import '../services/api_service.dart';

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

  http.Client? _sseClient;
  StreamSubscription<String>? _sseSub;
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
      _sseClient?.close();
      _sseClient = http.Client();
      final uri = Uri.parse(
        '${Env.apiUrl}/notifications/stream?token=${Uri.encodeComponent(token)}',
      );
      final req = http.Request('GET', uri);
      req.headers['Accept'] = 'text/event-stream';
      req.headers['Cache-Control'] = 'no-cache';

      final streamed = await _sseClient!.send(req);
      if (streamed.statusCode != 200) {
        _scheduleReconnect(token);
        return;
      }

      String currentEvent = '';
      final dataLines = <String>[];

      _sseSub = streamed.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
        (line) {
          if (line.isEmpty) {
            if (dataLines.isNotEmpty) {
              try {
                final decoded = jsonDecode(dataLines.join('\n'));
                if (decoded is Map<String, dynamic>) {
                  if (currentEvent == 'notification_created') {
                    final id = (decoded['_id'] ?? '').toString();
                    final exists = id.isNotEmpty &&
                        notifications.any((n) => (n['_id'] ?? '').toString() == id);
                    if (!exists) {
                      notifications.insert(0, decoded);
                      notifyListeners();
                      onNotificationReceived?.call(decoded);
                    }
                  } else if (currentEvent == 'user_blocked') {
                    onForceLogout?.call('Your account has been blocked by an administrator.');
                  } else if (currentEvent == 'user_deleted') {
                    onForceLogout?.call('Your account has been removed.');
                  }
                }
              } catch (_) {}
            }
            currentEvent = '';
            dataLines.clear();
          } else if (line.startsWith('event:')) {
            currentEvent = line.substring(6).trim();
          } else if (line.startsWith('data:')) {
            dataLines.add(line.substring(5).trim());
          }
        },
        onError: (_) => _scheduleReconnect(token),
        onDone: () => _scheduleReconnect(token),
        cancelOnError: true,
      );
    } catch (_) {
      _scheduleReconnect(token);
    }
  }

  void _scheduleReconnect(String token) {
    _sseSub?.cancel();
    _sseSub = null;
    if (!_sseActive) return;
    Future.delayed(const Duration(seconds: 5), () {
      if (_sseActive) _connectSSE(token);
    });
  }

  void stopNotificationSSE() {
    _sseActive = false;
    _sseSub?.cancel();
    _sseSub = null;
    _sseClient?.close();
    _sseClient = null;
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
