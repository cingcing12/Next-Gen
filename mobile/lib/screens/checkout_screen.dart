import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/store_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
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
  final GlobalKey _qrBoundaryKey = GlobalKey();
  bool _downloadingQr = false;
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
      _telegramCtrl.text = auth.user!.telegramUsername;
      _addressCtrl.text = auth.user!.address;
      _locationCtrl.text = auth.user!.location;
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
    if (isError) {
      AppToast.error(context, msg);
    } else {
      AppToast.success(context, msg);
    }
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

  Future<void> _downloadQr(double total) async {
    if (_qrBytes == null || _downloadingQr) return;
    setState(() => _downloadingQr = true);
    try {
      final boundary =
          _qrBoundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      Uint8List qrPngBytes = _qrBytes!;
      if (boundary != null) {
        final image = await boundary.toImage(pixelRatio: 3.0);
        final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
        if (byteData != null) {
          qrPngBytes = byteData.buffer.asUint8List();
        }
      }

      final doc = pw.Document();
      final qrImage = pw.MemoryImage(qrPngBytes);

      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a5,
          margin: const pw.EdgeInsets.all(24),
          build: (ctx) => pw.Center(
            child: pw.Column(
              mainAxisSize: pw.MainAxisSize.min,
              children: [
                pw.Text(
                  'NEXT-GEN STREETWEAR',
                  style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  'Bakong KHQR Payment',
                  style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
                ),
                pw.SizedBox(height: 16),
                pw.Image(qrImage, width: 220, height: 220),
                pw.SizedBox(height: 14),
                pw.Text(
                  'Total: \$${total.toStringAsFixed(2)}',
                  style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold),
                ),
              ],
            ),
          ),
        ),
      );

      final pdfBytes = await doc.save();
      await Printing.sharePdf(
        bytes: pdfBytes,
        filename: 'NextGen_KHQR_${DateTime.now().millisecondsSinceEpoch}.pdf',
      );
      if (mounted) _showSnack('QR code ready to save');
    } catch (e) {
      if (mounted) _showSnack('Could not download QR: $e', isError: true);
    } finally {
      if (mounted) setState(() => _downloadingQr = false);
    }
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
                : (active ? Theme.of(context).colorScheme.primary : AppColors.surfaceAlt),
            shape: BoxShape.circle,
          ),
          child: done
              ? const Icon(Icons.check, size: 13, color: Colors.white)
              : Text(
                  '$num',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: active ? Theme.of(context).colorScheme.onPrimary : AppColors.textMuted,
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
                      color: selected ? Theme.of(context).colorScheme.primary : AppColors.border,
                      width: selected ? 1.6 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        selected ? Icons.check_circle : Icons.radio_button_off,
                        size: 20,
                        color: selected ? Theme.of(context).colorScheme.primary : AppColors.textMuted,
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
            color: selected ? Theme.of(context).colorScheme.primary : AppColors.border,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 22, color: Theme.of(context).colorScheme.primary),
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
              color: selected ? Theme.of(context).colorScheme.primary : AppColors.textMuted,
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
              RepaintBoundary(
                key: _qrBoundaryKey,
                child: Container(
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
                      ? SizedBox(
                          width: 210,
                          height: 210,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Image.memory(_qrBytes!, width: 210, height: 210),
                              // Center NEXT-GEN STREETWEAR Logo Badge inside QR
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: AppColors.border, width: 1.5),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.12),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: const BrandLogo(titleSize: 10),
                              ),
                            ],
                          ),
                        )
                      : const SizedBox(
                          width: 210,
                          height: 210,
                          child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
                        ),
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

          const SizedBox(height: 14),
          SizedBox(
            width: 238,
            child: OutlinedButton.icon(
              onPressed: (_qrBytes == null || _downloadingQr) ? null : () => _downloadQr(total),
              icon: _downloadingQr
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                    )
                  : const Icon(Icons.download_rounded, size: 17),
              label: Text(_downloadingQr ? 'Preparing QR...' : 'Download QR'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),

          const SizedBox(height: 16),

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
    return _OrderConfirmedCelebration(
      paymentMethod: _paymentMethod,
      deliveryName: _selectedShipping?.name ?? 'Standard',
      totalAmount: _finalPaidAmount,
      onViewOrder: _confirmedOrder == null
          ? null
          : () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (_) => OrderDetailScreen(order: _confirmedOrder!),
                ),
              );
            },
      onContinueShopping: () =>
          Navigator.of(context).popUntil((r) => r.isFirst),
    );
  }
}

class _ConfettiParticle {
  final double startX;
  final double driftX;
  final double speed;
  final double delay;
  final double size;
  final double aspect;
  final double spinSpeed;
  final double initialAngle;
  final Color color;
  final bool isCircle;

  const _ConfettiParticle({
    required this.startX,
    required this.driftX,
    required this.speed,
    required this.delay,
    required this.size,
    required this.aspect,
    required this.spinSpeed,
    required this.initialAngle,
    required this.color,
    required this.isCircle,
  });
}

class _OrderConfirmedCelebration extends StatefulWidget {
  final String paymentMethod;
  final String deliveryName;
  final double totalAmount;
  final VoidCallback? onViewOrder;
  final VoidCallback onContinueShopping;

  const _OrderConfirmedCelebration({
    required this.paymentMethod,
    required this.deliveryName,
    required this.totalAmount,
    required this.onViewOrder,
    required this.onContinueShopping,
  });

  @override
  State<_OrderConfirmedCelebration> createState() =>
      _OrderConfirmedCelebrationState();
}

class _OrderConfirmedCelebrationState extends State<_OrderConfirmedCelebration>
    with TickerProviderStateMixin {
  late final AnimationController _confettiController;
  late final AnimationController _entranceController;
  late final AnimationController _pulseController;
  late final AnimationController _spinController;
  late final List<_ConfettiParticle> _particles;

  static const _confettiColors = [
    Color(0xFF6366F1),
    Color(0xFF8B5CF6),
    Color(0xFF10B981),
    Color(0xFFF59E0B),
    Color(0xFFEC4899),
    Color(0xFF3B82F6),
  ];

  @override
  void initState() {
    super.initState();
    final rng = math.Random(42);
    _particles = List.generate(30, (i) {
      return _ConfettiParticle(
        startX: rng.nextDouble(),
        driftX: (rng.nextDouble() - 0.5) * 0.26,
        speed: 0.72 + rng.nextDouble() * 0.45,
        delay: rng.nextDouble() * 0.22,
        size: 6 + rng.nextDouble() * 6,
        aspect: 0.55 + rng.nextDouble() * 0.55,
        spinSpeed: (rng.nextBool() ? 1 : -1) * (3.0 + rng.nextDouble() * 5.0),
        initialAngle: rng.nextDouble() * math.pi * 2,
        color: _confettiColors[i % _confettiColors.length],
        isCircle: i % 4 == 0,
      );
    });

    _confettiController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..forward();

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    )..forward();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();

    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 9),
    )..repeat();
  }

  @override
  void dispose() {
    _confettiController.dispose();
    _entranceController.dispose();
    _pulseController.dispose();
    _spinController.dispose();
    super.dispose();
  }

  Widget _staggered({
    required double start,
    required double end,
    required Widget child,
  }) {
    final curve = CurvedAnimation(
      parent: _entranceController,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: curve,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.12),
          end: Offset.zero,
        ).animate(curve),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final checkScale = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.0, 0.55, curve: Curves.elasticOut),
    );

    const steps = ['Order Placed', 'Processing', 'Shipped', 'Delivered'];

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              // Animated check badge with pulsing outer rings & spinning dashed ring
              SizedBox(
                width: 96,
                height: 96,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    AnimatedBuilder(
                      animation: _pulseController,
                      builder: (_, _) {
                        final t = _pulseController.value;
                        final scale = 0.88 + t * 0.44;
                        final opacity = (1.0 - t) * 0.35;
                        return Transform.scale(
                          scale: scale,
                          child: Container(
                            width: 82,
                            height: 82,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.success.withValues(alpha: opacity),
                                width: 2,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    RotationTransition(
                      turns: _spinController,
                      child: CustomPaint(
                        size: const Size(80, 80),
                        painter: _DashedRingPainter(
                          color: AppColors.success.withValues(alpha: 0.35),
                        ),
                      ),
                    ),
                    ScaleTransition(
                      scale: checkScale,
                      child: Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: AppColors.success,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.success.withValues(alpha: 0.28),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          color: Colors.white,
                          size: 34,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              _staggered(
                start: 0.15,
                end: 0.5,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.successBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.verified_rounded,
                        size: 13,
                        color: AppColors.success,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        widget.paymentMethod == 'bakong'
                            ? 'PAYMENT CONFIRMED'
                            : 'ORDER PLACED',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppColors.success,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),

              _staggered(
                start: 0.22,
                end: 0.58,
                child: const Text(
                  'Order Confirmed!',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: 6),

              _staggered(
                start: 0.28,
                end: 0.64,
                child: const Text(
                  'Thank you for shopping with Next-Gen. Your order is confirmed and being prepared for delivery.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 18),

              _staggered(
                start: 0.36,
                end: 0.72,
                child: Container(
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
                            const Text(
                              'STATUS',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              widget.paymentMethod == 'bakong' ? 'Paid' : 'COD',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.success,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            const Text(
                              'DELIVERY',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              widget.deliveryName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            const Text(
                              'TOTAL',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '\$${widget.totalAmount.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 4-step delivery progress strip (matching web Checkout.vue)
              _staggered(
                start: 0.44,
                end: 0.82,
                child: Row(
                  children: List.generate(steps.length, (i) {
                    final active = i == 0;
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: i < steps.length - 1 ? 6 : 0),
                        child: Column(
                          children: [
                            Container(
                              height: 4,
                              decoration: BoxDecoration(
                                color: active
                                    ? AppColors.success
                                    : AppColors.border,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              steps[i],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: active
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: active
                                    ? AppColors.success
                                    : AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 20),

              _staggered(
                start: 0.52,
                end: 0.95,
                child: Column(
                  children: [
                    if (widget.onViewOrder != null) ...[
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: widget.onViewOrder,
                          child: const Text('View Order & Invoice'),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: widget.onContinueShopping,
                        child: const Text('Continue Shopping →'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Confetti burst overlay
        Positioned.fill(
          child: IgnorePointer(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: AnimatedBuilder(
                animation: _confettiController,
                builder: (_, _) {
                  if (_confettiController.isCompleted) {
                    return const SizedBox.shrink();
                  }
                  return CustomPaint(
                    painter: _ConfettiPainter(
                      progress: _confettiController.value,
                      particles: _particles,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DashedRingPainter extends CustomPainter {
  final Color color;

  const _DashedRingPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    final rect = Rect.fromLTWH(2, 2, size.width - 4, size.height - 4);
    const dashCount = 12;
    const step = (math.pi * 2) / dashCount;
    for (int i = 0; i < dashCount; i++) {
      canvas.drawArc(rect, i * step, step * 0.52, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRingPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _ConfettiPainter extends CustomPainter {
  final double progress;
  final List<_ConfettiParticle> particles;

  const _ConfettiPainter({required this.progress, required this.particles});

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      final local = ((progress - p.delay) / (1.0 - p.delay)).clamp(0.0, 1.0);
      if (local <= 0) continue;

      final y = -16 + (size.height + 32) * Curves.easeOutQuad.transform(local * p.speed > 1 ? 1 : local * p.speed);
      final x = p.startX * size.width +
          p.driftX * size.width * local +
          math.sin(local * math.pi * 3 + p.initialAngle) * 10;

      final opacity = local < 0.7 ? 1.0 : (1.0 - (local - 0.7) / 0.3).clamp(0.0, 1.0);
      final paint = Paint()..color = p.color.withValues(alpha: opacity * 0.9);

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.initialAngle + local * p.spinSpeed * math.pi);

      if (p.isCircle) {
        canvas.drawCircle(Offset.zero, p.size * 0.42, paint);
      } else {
        final rect = Rect.fromCenter(
          center: Offset.zero,
          width: p.size,
          height: p.size * p.aspect,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(1.5)),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
