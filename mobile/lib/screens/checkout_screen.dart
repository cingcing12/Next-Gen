import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/store_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'account_screen.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _cityCtrl = TextEditingController(text: 'Phnom Penh');

  String _paymentMethod = 'bakong'; // 'bakong' or 'cod'
  ShippingMethod? _selectedShipping;

  bool _submitting = false;
  int _step = 1; // 1 = form, 2 = Bakong QR, 3 = Success

  String? _orderId;
  String? _md5;
  Uint8List? _qrBytes;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    final store = context.read<StoreProvider>();
    if (auth.user != null) {
      _nameCtrl.text = auth.user!.fullName;
      _phoneCtrl.text = auth.user!.phone;
    }
    if (store.shippingMethods.isNotEmpty) {
      _selectedShipping = store.shippingMethods.first;
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _cityCtrl.dispose();
    super.dispose();
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppColors.danger : AppColors.primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  double get _shippingFee => _selectedShipping?.fee ?? 0;

  Future<void> _placeOrder() async {
    final auth = context.read<AuthProvider>();
    if (!auth.isAuthenticated) {
      _showSnack('Please sign in before placing an order.', isError: true);
      return;
    }

    if (_nameCtrl.text.trim().isEmpty ||
        _phoneCtrl.text.trim().isEmpty ||
        _addressCtrl.text.trim().isEmpty) {
      _showSnack('Please fill in your name, phone, and address.', isError: true);
      return;
    }

    final cart = context.read<CartProvider>();
    final store = context.read<StoreProvider>();
    if (cart.items.isEmpty) {
      _showSnack('Your cart is empty.', isError: true);
      return;
    }

    setState(() => _submitting = true);

    try {
      final itemsPrice = cart.totalPrice;
      final totalPrice = itemsPrice + _shippingFee;

      final orderRes = await ApiService.post('/orders', {
        'orderItems': cart.items.map((e) => e.toJson()).toList(),
        'shippingAddress': {
          'fullName': _nameCtrl.text.trim(),
          'phone': _phoneCtrl.text.trim(),
          'address': _addressCtrl.text.trim(),
          'city': _cityCtrl.text.trim(),
        },
        'paymentMethod': _paymentMethod,
        'shippingMethod': _selectedShipping?.name ?? 'Standard',
        'itemsPrice': itemsPrice,
        'shippingPrice': _shippingFee,
        'totalPrice': totalPrice,
      });

      final createdOrderId = (orderRes['_id'] ?? '').toString();
      _orderId = createdOrderId;

      if (_paymentMethod == 'cod') {
        cart.clear();
        await store.fetchMyOrders();
        if (mounted) setState(() => _step = 3);
        return;
      }

      // Generate Bakong KHQR
      final qrRes = await ApiService.post('/bakong/generate', {
        'orderId': createdOrderId,
        'amount': totalPrice,
      });

      final qrImage = (qrRes['qrImage'] ?? '').toString();
      final md5 = (qrRes['md5'] ?? '').toString();
      Uint8List? bytes;
      if (qrImage.contains(',')) {
        bytes = base64Decode(qrImage.split(',').last);
      }

      setState(() {
        _md5 = md5;
        _qrBytes = bytes;
        _step = 2;
      });

      _startPolling();
    } catch (e) {
      _showSnack(e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      if (_md5 == null || _orderId == null) return;
      try {
        final res = await ApiService.post('/bakong/check', {
          'md5': _md5,
          'orderId': _orderId,
        });
        if (res is Map && res['success'] == true) {
          _pollTimer?.cancel();
          if (!mounted) return;
          final cart = context.read<CartProvider>();
          final store = context.read<StoreProvider>();
          cart.clear();
          await store.fetchMyOrders();
          await store.fetchProducts();
          if (mounted) setState(() => _step = 3);
        }
      } catch (_) {}
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final cart = context.watch<CartProvider>();
    final store = context.watch<StoreProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _step == 2
              ? 'Bakong KHQR Payment'
              : _step == 3
                  ? 'Order Confirmed'
                  : 'Checkout',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: !auth.isAuthenticated
          ? Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    'Sign in to complete checkout',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'You need an account to place orders and track delivery.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => Scaffold(
                              appBar: AppBar(title: const Text('Account')),
                              body: const AccountScreen(),
                            ),
                          ),
                        );
                      },
                      child: const Text('Sign in / Create account'),
                    ),
                  ),
                ],
              ),
            )
          : _step == 3
              ? _buildSuccess()
              : _step == 2
                  ? _buildBakongQr(cart.totalPrice + _shippingFee)
                  : _buildCheckoutForm(cart, store),
    );
  }

  Widget _buildCheckoutForm(CartProvider cart, StoreProvider store) {
    final total = cart.totalPrice + _shippingFee;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Shipping Address
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Shipping Details', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Full Name'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone Number'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _addressCtrl,
                decoration: const InputDecoration(labelText: 'Street / House Address'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _cityCtrl,
                decoration: const InputDecoration(labelText: 'City / Province'),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // Shipping Method
        if (store.shippingMethods.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Delivery Method', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                ...store.shippingMethods.map((m) {
                  final selected = _selectedShipping?.id == m.id;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    onTap: () => setState(() => _selectedShipping = m),
                    leading: Icon(
                      selected ? Icons.radio_button_checked : Icons.radio_button_off,
                      color: AppColors.primary,
                    ),
                    title: Text(m.name, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                    subtitle: m.estimatedDays.isNotEmpty
                        ? Text(m.estimatedDays, style: const TextStyle(fontSize: 11.5))
                        : null,
                    trailing: Text(
                      m.fee <= 0 ? 'Free' : '\$${m.fee.toStringAsFixed(2)}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  );
                }),
              ],
            ),
          ),

        const SizedBox(height: 14),

        // Payment Method
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Payment Method', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                onTap: () => setState(() => _paymentMethod = 'bakong'),
                leading: Icon(
                  _paymentMethod == 'bakong' ? Icons.radio_button_checked : Icons.radio_button_off,
                  color: AppColors.primary,
                ),
                title: const Text('Bakong KHQR', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                subtitle: const Text('Scan with ABA, ACLEDA, Wing, or any KHQR bank', style: TextStyle(fontSize: 11.5)),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                onTap: () => setState(() => _paymentMethod = 'cod'),
                leading: Icon(
                  _paymentMethod == 'cod' ? Icons.radio_button_checked : Icons.radio_button_off,
                  color: AppColors.primary,
                ),
                title: const Text('Cash on Delivery', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                subtitle: const Text('Pay when your package arrives', style: TextStyle(fontSize: 11.5)),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // Summary & Submit
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Subtotal', style: TextStyle(color: AppColors.textSecondary)),
                  Text('\$${cart.totalPrice.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Shipping', style: TextStyle(color: AppColors.textSecondary)),
                  Text('\$${_shippingFee.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
              const Divider(height: 20, color: AppColors.border),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Total', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  Text('\$${total.toStringAsFixed(2)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _submitting ? null : _placeOrder,
                  child: _submitting
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Text(_paymentMethod == 'bakong' ? 'Pay with Bakong KHQR' : 'Place Order'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBakongQr(double total) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Scan to Pay via Bakong KHQR',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                '\$${total.toStringAsFixed(2)} USD',
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 18),
              if (_qrBytes != null)
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Image.memory(_qrBytes!, width: 220, height: 220),
                )
              else
                const SizedBox(
                  height: 220,
                  child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
                ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Waiting for payment confirmation...',
                    style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSuccess() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: AppColors.successBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.check_circle_outline, color: AppColors.success, size: 30),
              ),
              const SizedBox(height: 14),
              const Text('Order Confirmed', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(
                _orderId != null && _orderId!.length >= 8
                    ? 'Order #${_orderId!.substring(_orderId!.length - 8).toUpperCase()} has been placed.'
                    : 'Your order has been placed successfully.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                  child: const Text('Back to Store'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
