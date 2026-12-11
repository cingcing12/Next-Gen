import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class OrderDetailScreen extends StatelessWidget {
  final Map<String, dynamic> order;
  const OrderDetailScreen({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    final id = (order['_id'] ?? '').toString();
    final shortId = id.length >= 8 ? id.substring(id.length - 8).toUpperCase() : id;
    final isPaid = order['isPaid'] == true;
    final isDelivered = order['isDelivered'] == true;
    final items = (order['orderItems'] is List) ? order['orderItems'] as List : [];
    final shipping = (order['shippingAddress'] is Map) ? order['shippingAddress'] as Map : {};
    final total = double.tryParse((order['totalPrice'] ?? 0).toString()) ?? 0;
    final shippingFee = double.tryParse((order['shippingPrice'] ?? 0).toString()) ?? 0;
    final subtotal = double.tryParse((order['itemsPrice'] ?? (total - shippingFee)).toString()) ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: Text('Invoice #$shortId', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Order Delivery Timeline
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Order Tracking', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                _timelineStep('Order Placed', 'Your order has been received.', true),
                _timelineStep('Payment Confirmed', isPaid ? 'Verified via Bakong / COD.' : 'Waiting for payment.', isPaid),
                _timelineStep('Delivered', isDelivered ? 'Package delivered.' : 'Preparing / in transit.', isDelivered, isLast: true),
              ],
            ),
          ),

          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const BrandLogo(titleSize: 18),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text('INVOICE', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
                        Text('#$shortId', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: isPaid ? AppColors.successBg : AppColors.warningBg,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isPaid ? 'PAID' : 'PENDING',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: isPaid ? AppColors.success : AppColors.warning,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(height: 28, color: AppColors.border),
                const Text('BILLED TO', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
                const SizedBox(height: 4),
                Text((shipping['fullName'] ?? 'Customer').toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                Text((shipping['address'] ?? '').toString(), style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                Text((shipping['phone'] ?? '').toString(), style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                const Divider(height: 28, color: AppColors.border),
                const Text('ITEMS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
                const SizedBox(height: 8),
                ...items.map((raw) {
                  final item = raw is Map ? raw : {};
                  final qty = int.tryParse((item['qty'] ?? 1).toString()) ?? 1;
                  final price = double.tryParse((item['price'] ?? 0).toString()) ?? 0;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text((item['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                              Text(
                                'Qty: $qty${item['size'] != null ? ' · ${item['size']}' : ''}',
                                style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '\$${(price * qty).toStringAsFixed(2)}',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                        ),
                      ],
                    ),
                  );
                }),
                const Divider(height: 28, color: AppColors.border),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Subtotal', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                    Text('\$${subtotal.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Shipping', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                    Text('\$${shippingFee.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Total', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                    Text('\$${total.toStringAsFixed(2)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _timelineStep(String title, String subtitle, bool done, {bool isLast = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Icon(
              done ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 18,
              color: done ? AppColors.success : AppColors.textMuted,
            ),
            if (!isLast)
              Container(
                width: 1.5,
                height: 24,
                color: done ? AppColors.success : AppColors.border,
              ),
          ],
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: done ? AppColors.textPrimary : AppColors.textSecondary)),
                Text(subtitle, style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
