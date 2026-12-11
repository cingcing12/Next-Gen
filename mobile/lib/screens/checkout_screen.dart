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
import 'login_screen.dart';
import 'order_detail_screen.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _telegramCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();

  String _paymentMethod = 'bakong'; // 'bakong' or 'cod'
  ShippingMethod? _selectedShipping;

  bool _submitting = false;
  int _step = 1; // 1 = Shipping, 2 = Bakong QR, 3 = Confirmed

  String? _orderId;
  String? _md5;
  Uint8List? _qrBytes;
  double _finalPaidAmount = 0;
  Map<String, dynamic>? _confirmedOrder;

  Timer? _pollTimer;
  Timer? _countdownTimer;
  int _countdownSeconds = 300;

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
    _countdownTimer?.cancel();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _telegramCtrl.dispose();
    _addressCtrl.dispose();
    _locationCtrl.dispose();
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

  String get _countdownFormatted {
    final m = (_countdownSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (_countdownSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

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
      _finalPaidAmount = totalPrice;

      final orderRes = await ApiService.post('/orders', {
        'orderItems': cart.items.map((e) => e.toJson()).toList(),
        'shippingAddress': {
          'fullName': _nameCtrl.text.trim(),
          'phone': _phoneCtrl.text.trim(),
          'telegramUsername': _telegramCtrl.text.trim(),
          'address': _addressCtrl.text.trim(),
          'location': _locationCtrl.text.trim(),
        },
        'paymentMethod': _paymentMethod,
        'deliveryCompany': _selectedShipping?.name ?? 'Standard',
        'itemsPrice': itemsPrice,
        'shippingPrice': _shippingFee,
        'totalPrice': totalPrice,
      });

      final createdOrderId = (orderRes['_id'] ?? '').toString();
      _orderId = createdOrderId;
      _confirmedOrder = orderRes is Map<String, dynamic> ? orderRes : null;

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
        _countdownSeconds = 300;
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
    _countdownTimer?.cancel();

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_countdownSeconds > 0) {
        setState(() => _countdownSeconds--);
      } else {
        _pollTimer?.cancel();
        _countdownTimer?.cancel();
      }
    });

    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      if (_md5 == null || _orderId == null) return;
      try {
        final res = await ApiService.post('/bakong/check', {
          'md5': _md5,
          'orderId': _orderId,
        });
        if (res is Map && res['success'] == true) {
          _pollTimer?.cancel();
          _countdownTimer?.cancel();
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

  void _cancelPayment() {
    _pollTimer?.cancel();
    _countdownTimer?.cancel();
    setState(() => _step = 1);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final cart = context.watch<CartProvider>();
    final store = context.watch<StoreProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Checkout', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.border),
        ),
      ),
      body: !auth.isAuthenticated
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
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
                              MaterialPageRoute(builder: (_) => const LoginScreen()),
                            );
                          },
                          child: const Text('Sign in / Create account'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // 3-Step Indicator Bar
                _buildStepIndicator(),
                const SizedBox(height: 16),

                if (_step == 3)
                  _buildConfirmedView()
                else if (_step == 2)
                  _buildBakongQrView(cart.totalPrice + _shippingFee)
                else ...[
                  // Dark Order Summary Receipt Card (Matches Web Right Sidebar)
                  _buildOrderSummaryCard(cart),
                  const SizedBox(height: 16),
                  _buildShippingAndPaymentForm(store),
                ],
              ],
            ),
    );
  }

  Widget _buildStepIndicator() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          _stepPill(1, 'Shipping', _step >= 1),
          const Expanded(child: Divider(color: AppColors.border, indent: 8, endIndent: 8)),
          _stepPill(2, 'Payment', _step >= 2),
          const Expanded(child: Divider(color: AppColors.border, indent: 8, endIndent: 8)),
          _stepPill(3, 'Confirmed', _step >= 3),
        ],
      ),
    );
  }

  Widget _stepPill(int num, String label, bool active) {
    final done = _step > num;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: done
                ? AppColors.success
                : (active ? AppColors.primary : AppColors.surfaceAlt),
            shape: BoxShape.circle,
          ),
          child: done
              ? const Icon(Icons.check, size: 13, color: Colors.white)
              : Text(
                  '$num',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: active ? Colors.white : AppColors.textMuted,
                  ),
                ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? AppColors.textPrimary : AppColors.textMuted,
          ),
        ),
      ],
    );
  }

  Widget _buildOrderSummaryCard(CartProvider cart) {
    final total = cart.totalPrice + _shippingFee;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Order Summary',
                style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${cart.items.length}',
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...cart.items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      width: 44,
                      height: 44,
                      color: Colors.white12,
                      child: Image.network(
                        item.image,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const Icon(Icons.shopping_bag_outlined, color: Colors.white54, size: 18),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        Text(
                          [
                            'Qty: ${item.qty}',
                            if (item.size != null) item.size!,
                            if (item.color != null) item.color!,
                          ].join(' · '),
                          style: const TextStyle(color: Colors.white60, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '\$${(item.price * item.qty).toStringAsFixed(2)}',
                    style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),

          // Dashed receipt line
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: LayoutBuilder(
              builder: (_, constraints) {
                const dashWidth = 6.0;
                final count = (constraints.maxWidth / (dashWidth * 2)).floor();
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(
                    count,
                    (_) => Container(width: dashWidth, height: 1, color: Colors.white24),
                  ),
                );
              },
            ),
          ),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Subtotal', style: TextStyle(color: Colors.white70, fontSize: 13)),
              Text('\$${cart.totalPrice.toStringAsFixed(2)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Shipping${_selectedShipping != null ? ' (${_selectedShipping!.name})' : ''}',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              Text(
                _shippingFee <= 0 ? 'FREE' : '\$${_shippingFee.toStringAsFixed(2)}',
                style: TextStyle(
                  color: _shippingFee <= 0 ? const Color(0xFF34D399) : Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(color: Colors.white.withValues(alpha: 0.14), height: 1),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Total Due', style: TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w500)),
              Text(
                '\$${total.toStringAsFixed(2)}',
                style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildShippingAndPaymentForm(StoreProvider store) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.location_on_outlined, size: 20),
              SizedBox(width: 8),
              Text('Shipping Details', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 14),

          const Text('Full Name *', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          TextField(controller: _nameCtrl, decoration: const InputDecoration(hintText: 'e.g. John Doe')),
          const SizedBox(height: 12),

          const Text('Phone Number *', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          TextField(
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(hintText: 'e.g. 012 345 678'),
          ),
          const SizedBox(height: 12),

          const Text('Telegram Username', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          TextField(
            controller: _telegramCtrl,
            decoration: const InputDecoration(hintText: 'username', prefixText: '@ '),
          ),
          const SizedBox(height: 12),

          const Text('Full Address *', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          TextField(
            controller: _addressCtrl,
            maxLines: 2,
            decoration: const InputDecoration(hintText: 'House #, Street, Sangkat, Khan, City...'),
          ),
          const SizedBox(height: 12),

          const Text('Location (Optional Link)', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          TextField(
            controller: _locationCtrl,
            decoration: const InputDecoration(hintText: 'Google Maps link'),
          ),

          if (store.shippingMethods.isNotEmpty) ...[
            const SizedBox(height: 20),
            const Text('Delivery Method', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            ...store.shippingMethods.map((m) {
              final selected = _selectedShipping?.id == m.id;
              return GestureDetector(
                onTap: () => setState(() => _selectedShipping = m),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: selected ? AppColors.surfaceAlt : AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: selected ? AppColors.primary : AppColors.border,
                      width: selected ? 1.6 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        selected ? Icons.check_circle : Icons.radio_button_off,
                        size: 20,
                        color: selected ? AppColors.primary : AppColors.textMuted,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(m.name, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                            Text(
                              [
                                if (m.description.isNotEmpty) m.description else 'Standard delivery',
                                if (m.estimatedDays.isNotEmpty) '(${m.estimatedDays})',
                              ].join(' · '),
                              style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        m.fee <= 0 ? 'Free' : '+\$${m.fee.toStringAsFixed(2)}',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],

          const SizedBox(height: 16),
          const Text('Payment Method', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          _paymentOption(
            value: 'bakong',
            title: 'Bakong KHQR',
            subtitle: 'Scan with ABA, ACLEDA, Wing, or any KHQR bank',
            icon: Icons.qr_code_2_rounded,
          ),
          _paymentOption(
            value: 'cod',
            title: 'Cash on Delivery',
            subtitle: 'Pay when your package arrives',
            icon: Icons.payments_outlined,
          ),

          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _submitting ? null : _placeOrder,
              style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 15)),
              child: _submitting
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Text(_paymentMethod == 'bakong' ? 'Proceed to Payment' : 'Place Order'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _paymentOption({
    required String value,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final selected = _paymentMethod == value;
    return GestureDetector(
      onTap: () => setState(() => _paymentMethod = value),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? AppColors.surfaceAlt : AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 22, color: AppColors.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                  Text(subtitle, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                ],
              ),
            ),
            Icon(
              selected ? Icons.check_circle : Icons.radio_button_off,
              size: 20,
              color: selected ? AppColors.primary : AppColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBakongQrView(double total) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.surfaceAlt,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.verified_user_outlined, color: AppColors.primary),
          ),
          const SizedBox(height: 12),
          const Text('Secure Payment', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          const Text(
            'Scan the KHQR code below using your Bakong app or any supported mobile banking app.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 20),

          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.border),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: _qrBytes != null
                    ? Image.memory(_qrBytes!, width: 210, height: 210)
                    : const SizedBox(
                        width: 210,
                        height: 210,
                        child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
                      ),
              ),
              Positioned(
                top: -10,
                right: -10,
                child: Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE12A27),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white, width: 2.5),
                  ),
                  child: const Text(
                    'B',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Total Amount:', style: TextStyle(color: Colors.white70, fontSize: 13)),
                Text(
                  '\$${total.toStringAsFixed(2)}',
                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.dangerBg,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(color: AppColors.danger, shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
                Text(
                  'Awaiting payment · $_countdownFormatted',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.danger),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),
          TextButton(
            onPressed: _cancelPayment,
            child: const Text(
              'Cancel & Edit Details',
              style: TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600, fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConfirmedView() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.successBg,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.success.withValues(alpha: 0.3), width: 2),
            ),
            child: const Icon(Icons.check_rounded, color: AppColors.success, size: 34),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.successBg,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              _paymentMethod == 'bakong' ? 'PAYMENT CONFIRMED' : 'ORDER PLACED',
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.success, letterSpacing: 0.8),
            ),
          ),
          const SizedBox(height: 10),
          const Text('Order Confirmed!', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          const Text(
            'Thank you for shopping with Next-Gen. Your order is confirmed and being prepared for delivery.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 18),

          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      const Text('STATUS', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
                      const SizedBox(height: 3),
                      Text(
                        _paymentMethod == 'bakong' ? 'Paid' : 'COD',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.success),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    children: [
                      const Text('DELIVERY', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
                      const SizedBox(height: 3),
                      Text(
                        _selectedShipping?.name ?? 'Standard',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    children: [
                      const Text('TOTAL', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
                      const SizedBox(height: 3),
                      Text(
                        '\$${_finalPaidAmount.toStringAsFixed(2)}',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          if (_confirmedOrder != null) ...[
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (_) => OrderDetailScreen(order: _confirmedOrder!)),
                  );
                },
                child: const Text('View Order & Invoice'),
              ),
            ),
            const SizedBox(height: 8),
          ],
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
              child: const Text('Continue Shopping →'),
            ),
          ),
        ],
      ),
    );
  }
}
