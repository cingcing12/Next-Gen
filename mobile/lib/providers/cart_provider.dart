import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import '../services/api_service.dart';

class CartAddResult {
  final int addedQty;
  final int totalQty;
  final int maxStock;
  final bool capped;

  const CartAddResult({
    required this.addedQty,
    required this.totalQty,
    required this.maxStock,
    required this.capped,
  });
}

class CartStockException implements Exception {
  final String message;
  const CartStockException(this.message);

  @override
  String toString() => message;
}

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

  CartAddResult addToCart(
    Product product, {
    int qty = 1,
    String? size,
    String? color,
    bool throwIfMaxed = true,
  }) {
    final maxStock = product.resolveStock(color: color, size: size);
    if (maxStock <= 0) {
      throw const CartStockException('This variant is currently out of stock');
    }

    final unitPrice = product.discountedPrice(color: color, size: size);
    final img = product.resolveImage(color: color);

    final idx = _items.indexWhere(
      (i) => i.productId == product.id && i.size == size && i.color == color,
    );

    int addedQty = 0;
    int totalQty = 0;
    bool capped = false;

    if (idx != -1) {
      final existing = _items[idx];
      if (existing.qty >= maxStock) {
        if (throwIfMaxed) {
          throw CartStockException(
            'Only $maxStock in stock — already in your cart',
          );
        }
        return CartAddResult(
          addedQty: 0,
          totalQty: existing.qty,
          maxStock: maxStock,
          capped: true,
        );
      }

      final nextQty = existing.qty + qty;
      if (nextQty > maxStock) {
        addedQty = maxStock - existing.qty;
        existing.qty = maxStock;
        capped = true;
      } else {
        addedQty = qty;
        existing.qty = nextQty;
      }
      totalQty = existing.qty;
    } else {
      if (qty > maxStock) {
        addedQty = maxStock;
        capped = true;
      } else {
        addedQty = qty;
      }
      totalQty = addedQty;
      _items.add(
        CartItem(
          productId: product.id,
          name: product.name,
          image: img,
          price: unitPrice,
          qty: addedQty,
          size: size,
          color: color,
          maxStock: maxStock,
        ),
      );
    }

    _save();
    notifyListeners();

    if (addedQty > 0) {
      ApiService.post('/products/${product.id}/track-cart', {'qty': addedQty}).catchError((_) {});
    }

    return CartAddResult(
      addedQty: addedQty,
      totalQty: totalQty,
      maxStock: maxStock,
      capped: capped,
    );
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
