import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import '../services/api_service.dart';

class CartProvider extends ChangeNotifier {
  final List<CartItem> _items = [];

  List<CartItem> get items => List.unmodifiable(_items);
  int get totalItems => _items.fold(0, (sum, item) => sum + item.qty);
  double get totalPrice => _items.fold(0.0, (sum, item) => sum + (item.price * item.qty));

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('cart');
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List;
        _items
          ..clear()
          ..addAll(decoded.whereType<Map<String, dynamic>>().map(CartItem.fromJson));
        notifyListeners();
      } catch (_) {}
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('cart', jsonEncode(_items.map((e) => e.toJson()).toList()));
  }

  void addToCart(Product product, {int qty = 1, String? size, String? color}) {
    final maxStock = product.resolveStock(color: color, size: size);
    if (maxStock <= 0) {
      throw Exception('This variant is currently out of stock');
    }

    final unitPrice = product.discountedPrice(color: color, size: size);
    final img = product.resolveImage(color: color);

    final idx = _items.indexWhere(
      (i) => i.productId == product.id && i.size == size && i.color == color,
    );

    if (idx != -1) {
      final existing = _items[idx];
      final nextQty = existing.qty + qty;
      existing.qty = nextQty > maxStock ? maxStock : nextQty;
    } else {
      _items.add(
        CartItem(
          productId: product.id,
          name: product.name,
          image: img,
          price: unitPrice,
          qty: qty > maxStock ? maxStock : qty,
          size: size,
          color: color,
          maxStock: maxStock,
        ),
      );
    }

    _save();
    notifyListeners();

    ApiService.post('/products/${product.id}/track-cart', {'qty': qty}).catchError((_) {});
  }

  void updateQuantity(int index, int qty) {
    if (index < 0 || index >= _items.length) return;
    if (qty <= 0) {
      removeAt(index);
      return;
    }
    final max = _items[index].maxStock;
    _items[index].qty = qty > max ? max : qty;
    _save();
    notifyListeners();
  }

  void removeAt(int index) {
    if (index < 0 || index >= _items.length) return;
    final removed = _items.removeAt(index);
    _save();
    notifyListeners();
    ApiService.post('/products/${removed.productId}/untrack-cart', {'qty': removed.qty}).catchError((_) {});
  }

  void clear() {
    _items.clear();
    _save();
    notifyListeners();
  }
}
