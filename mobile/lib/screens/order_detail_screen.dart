import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

class OrderDetailScreen extends StatefulWidget {
  final Map<String, dynamic> order;
  const OrderDetailScreen({super.key, required this.order});

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  bool _exportingPdf = false;

  String _formatDate(String raw) {
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return raw.length >= 10 ? raw.substring(0, 10) : 'N/A';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final hour12 = (dt.hour % 12 == 0 ? 12 : dt.hour % 12).toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    final ampm = dt.hour >= 12 ? 'PM' : 'AM';
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year}, $hour12:$min $ampm';
  }

  Future<Uint8List> _buildInvoicePdf() async {
    final order = widget.order;
    final id = (order['_id'] ?? '').toString();
    final shortId = id.length >= 8 ? id.substring(id.length - 8).toUpperCase() : id;
    final isPaid = order['isPaid'] == true;
    final items = (order['orderItems'] is List) ? order['orderItems'] as List : [];
    final shipping = (order['shippingAddress'] is Map) ? order['shippingAddress'] as Map : {};
    final total = double.tryParse((order['totalPrice'] ?? 0).toString()) ?? 0;
    final shippingFee = double.tryParse((order['shippingPrice'] ?? 0).toString()) ?? 0;
    final subtotal = double.tryParse((order['itemsPrice'] ?? (total - shippingFee)).toString()) ?? 0;
    final paymentMethod = (order['paymentMethod'] ?? 'Bakong KHQR').toString();
    final dateIssued = _formatDate((order['createdAt'] ?? '').toString());
    final recipientName = (shipping['fullName'] ?? 'Customer').toString();
    final recipientAddress = (shipping['address'] ?? 'Standard Address').toString();
    final recipientPhone = (shipping['phone'] ?? '').toString();

    final doc = pw.Document();
    const slate900 = PdfColor.fromInt(0xFF0F172A);
    const slate600 = PdfColor.fromInt(0xFF475569);
    const slate400 = PdfColor.fromInt(0xFF94A3B8);
    const slate200 = PdfColor.fromInt(0xFFE2E8F0);
    const slate100 = PdfColor.fromInt(0xFFF1F5F9);
    const emerald700 = PdfColor.fromInt(0xFF047857);
    const emerald50 = PdfColor.fromInt(0xFFECFDF5);
    const amber700 = PdfColor.fromInt(0xFFB45309);
    const amber50 = PdfColor.fromInt(0xFFFFFBEB);

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        build: (pw.Context ctx) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Header
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'NEXT-GEN',
                        style: pw.TextStyle(
                          fontSize: 22,
                          fontWeight: pw.FontWeight.bold,
                          color: slate900,
                        ),
                      ),
                      pw.Text(
                        'STREETWEAR',
                        style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                          color: slate400,
                          letterSpacing: 2.2,
                        ),
                      ),
                      pw.SizedBox(height: 10),
                      pw.Text(
                        'Street 302, BKK1, Phnom Penh 120102\nsupport@nextgen.com  |  +855 12 345 678',
                        style: const pw.TextStyle(
                          fontSize: 9.5,
                          color: slate600,
                          lineSpacing: 3,
                        ),
                      ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        'INVOICE',
                        style: pw.TextStyle(
                          fontSize: 9.5,
                          fontWeight: pw.FontWeight.bold,
                          color: slate400,
                          letterSpacing: 1.5,
                        ),
                      ),
                      pw.SizedBox(height: 3),
                      pw.Text(
                        '#$shortId',
                        style: pw.TextStyle(
                          fontSize: 16,
                          fontWeight: pw.FontWeight.bold,
                          color: slate900,
                        ),
                      ),
                      pw.SizedBox(height: 6),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: pw.BoxDecoration(
                          color: isPaid ? emerald50 : amber50,
                          borderRadius: pw.BorderRadius.circular(5),
                          border: pw.Border.all(
                            color: isPaid ? emerald700 : amber700,
                            width: 0.6,
                          ),
                        ),
                        child: pw.Text(
                          isPaid ? 'PAID' : 'PENDING',
                          style: pw.TextStyle(
                            fontSize: 9,
                            fontWeight: pw.FontWeight.bold,
                            color: isPaid ? emerald700 : amber700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              pw.SizedBox(height: 22),
              pw.Divider(color: slate200, thickness: 1),
              pw.SizedBox(height: 18),

              // Billing & Details
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'BILLED TO',
                          style: pw.TextStyle(
                            fontSize: 9,
                            fontWeight: pw.FontWeight.bold,
                            color: slate400,
                            letterSpacing: 1,
                          ),
                        ),
                        pw.SizedBox(height: 5),
                        pw.Text(
                          recipientName,
                          style: pw.TextStyle(
                            fontSize: 12,
                            fontWeight: pw.FontWeight.bold,
                            color: slate900,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          recipientAddress,
                          style: const pw.TextStyle(fontSize: 10, color: slate600),
                        ),
                        if (recipientPhone.isNotEmpty) ...[
                          pw.SizedBox(height: 2),
                          pw.Text(
                            recipientPhone,
                            style: const pw.TextStyle(fontSize: 10, color: slate600),
                          ),
                        ],
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 24),
                  pw.SizedBox(
                    width: 200,
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'DETAILS',
                          style: pw.TextStyle(
                            fontSize: 9,
                            fontWeight: pw.FontWeight.bold,
                            color: slate400,
                            letterSpacing: 1,
                          ),
                        ),
                        pw.SizedBox(height: 5),
                        _pdfMetaRow('Date issued', dateIssued),
                        pw.SizedBox(height: 3),
                        _pdfMetaRow('Payment method', paymentMethod),
                        pw.SizedBox(height: 3),
                        _pdfMetaRow(
                          'Status',
                          isPaid ? 'Paid' : 'Pending',
                          valueColor: isPaid ? emerald700 : amber700,
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              pw.SizedBox(height: 22),

              // Table Header
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(vertical: 8),
                decoration: const pw.BoxDecoration(
                  border: pw.Border(
                    bottom: pw.BorderSide(color: slate200, width: 1),
                  ),
                ),
                child: pw.Row(
                  children: [
                    pw.Expanded(
                      flex: 5,
                      child: pw.Text(
                        'ITEM',
                        style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: slate400),
                      ),
                    ),
                    pw.SizedBox(
                      width: 45,
                      child: pw.Text(
                        'QTY',
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: slate400),
                      ),
                    ),
                    pw.SizedBox(
                      width: 70,
                      child: pw.Text(
                        'UNIT PRICE',
                        textAlign: pw.TextAlign.right,
                        style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: slate400),
                      ),
                    ),
                    pw.SizedBox(
                      width: 75,
                      child: pw.Text(
                        'AMOUNT',
                        textAlign: pw.TextAlign.right,
                        style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: slate400),
                      ),
                    ),
                  ],
                ),
              ),

              // Item Rows
              ...items.map((raw) {
                final item = raw is Map ? raw : {};
                final qty = int.tryParse((item['qty'] ?? 1).toString()) ?? 1;
                final price = double.tryParse((item['price'] ?? 0).toString()) ?? 0;
                final size = (item['size'] ?? '').toString();
                final color = (item['color'] ?? '').toString();
                final meta = [
                  if (size.isNotEmpty) 'Size: $size',
                  if (color.isNotEmpty && color.toLowerCase() != 'default') 'Color: $color',
                ].join('  |  ');

                return pw.Container(
                  padding: const pw.EdgeInsets.symmetric(vertical: 10),
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(
                      bottom: pw.BorderSide(color: slate100, width: 1),
                    ),
                  ),
                  child: pw.Row(
                    children: [
                      pw.Expanded(
                        flex: 5,
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              (item['name'] ?? '').toString(),
                              style: pw.TextStyle(
                                fontSize: 10.5,
                                fontWeight: pw.FontWeight.bold,
                                color: slate900,
                              ),
                            ),
                            if (meta.isNotEmpty) ...[
                              pw.SizedBox(height: 2),
                              pw.Text(
                                meta,
                                style: const pw.TextStyle(fontSize: 8.5, color: slate400),
                              ),
                            ],
                          ],
                        ),
                      ),
                      pw.SizedBox(
                        width: 45,
                        child: pw.Text(
                          '$qty',
                          textAlign: pw.TextAlign.center,
                          style: const pw.TextStyle(fontSize: 10, color: slate600),
                        ),
                      ),
                      pw.SizedBox(
                        width: 70,
                        child: pw.Text(
                          '\$${price.toStringAsFixed(2)}',
                          textAlign: pw.TextAlign.right,
                          style: const pw.TextStyle(fontSize: 10, color: slate600),
                        ),
                      ),
                      pw.SizedBox(
                        width: 75,
                        child: pw.Text(
                          '\$${(price * qty).toStringAsFixed(2)}',
                          textAlign: pw.TextAlign.right,
                          style: pw.TextStyle(
                            fontSize: 10.5,
                            fontWeight: pw.FontWeight.bold,
                            color: slate900,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),

              pw.SizedBox(height: 18),

              // Totals
              pw.Align(
                alignment: pw.Alignment.centerRight,
                child: pw.SizedBox(
                  width: 220,
                  child: pw.Column(
                    children: [
                      _pdfMetaRow('Subtotal', '\$${subtotal.toStringAsFixed(2)}'),
                      pw.SizedBox(height: 5),
                      _pdfMetaRow(
                        'Shipping',
                        shippingFee <= 0 ? 'FREE' : '\$${shippingFee.toStringAsFixed(2)}',
                        valueColor: shippingFee <= 0 ? emerald700 : slate900,
                      ),
                      pw.SizedBox(height: 8),
                      pw.Divider(color: slate200, thickness: 1),
                      pw.SizedBox(height: 8),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            'Total',
                            style: pw.TextStyle(
                              fontSize: 13,
                              fontWeight: pw.FontWeight.bold,
                              color: slate900,
                            ),
                          ),
                          pw.Text(
                            '\$${total.toStringAsFixed(2)}',
                            style: pw.TextStyle(
                              fontSize: 16,
                              fontWeight: pw.FontWeight.bold,
                              color: slate900,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              pw.Spacer(),
              pw.Divider(color: slate100, thickness: 1),
              pw.SizedBox(height: 10),
              pw.Center(
                child: pw.Text(
                  'Thank you for shopping with Next-Gen Streetwear.',
                  style: const pw.TextStyle(fontSize: 9.5, color: slate400),
                ),
              ),
            ],
          );
        },
      ),
    );

    return doc.save();
  }

  pw.Widget _pdfMetaRow(String label, String value, {PdfColor? valueColor}) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(label, style: const pw.TextStyle(fontSize: 9.5, color: PdfColor.fromInt(0xFF64748B))),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 9.5,
            fontWeight: pw.FontWeight.bold,
            color: valueColor ?? const PdfColor.fromInt(0xFF0F172A),
          ),
        ),
      ],
    );
  }

  Future<void> _savePdfInvoice() async {
    final id = (widget.order['_id'] ?? '').toString();
    final shortId = id.length >= 8 ? id.substring(id.length - 8).toUpperCase() : id;
    setState(() => _exportingPdf = true);
    try {
      final bytes = await _buildInvoicePdf();
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'NextGen_Invoice_$shortId.pdf',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not export PDF: $e'),
          backgroundColor: AppColors.danger,
        ),
      );
    } finally {
      if (mounted) setState(() => _exportingPdf = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final id = (order['_id'] ?? '').toString();
    final shortId = id.length >= 8 ? id.substring(id.length - 8).toUpperCase() : id;
    final isPaid = order['isPaid'] == true;
    final items = (order['orderItems'] is List) ? order['orderItems'] as List : [];
    final shipping = (order['shippingAddress'] is Map) ? order['shippingAddress'] as Map : {};
    final total = double.tryParse((order['totalPrice'] ?? 0).toString()) ?? 0;
    final shippingFee = double.tryParse((order['shippingPrice'] ?? 0).toString()) ?? 0;
    final subtotal = double.tryParse((order['itemsPrice'] ?? (total - shippingFee)).toString()) ?? 0;
    final paymentMethod = (order['paymentMethod'] ?? 'Bakong KHQR').toString();
    final dateIssued = _formatDate((order['createdAt'] ?? '').toString());
    final recipientName = (shipping['fullName'] ?? 'Customer').toString();
    final recipientAddress = (shipping['address'] ?? 'Standard Address').toString();
    final recipientPhone = (shipping['phone'] ?? '').toString();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: const Text(
          'Invoice',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            onPressed: _exportingPdf ? null : _savePdfInvoice,
            tooltip: 'Save PDF',
            icon: _exportingPdf
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                  )
                : const Icon(Icons.picture_as_pdf_outlined, size: 20, color: AppColors.textPrimary),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.border),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.03),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header: Brand Logo + Store Info | INVOICE #ID + Status
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          BrandLogo(titleSize: 19),
                          SizedBox(height: 10),
                          Text(
                            'Street 302, BKK1, Phnom Penh 120102\nsupport@nextgen.com · +855 12 345 678',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: AppColors.textSecondary,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'INVOICE',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textMuted,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '#$shortId',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                          decoration: BoxDecoration(
                            color: isPaid ? const Color(0xFFECFDF5) : const Color(0xFFFFFBEB),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: isPaid ? const Color(0xFFA7F3D0) : const Color(0xFFFDE68A),
                            ),
                          ),
                          child: Text(
                            isPaid ? 'PAID' : 'PENDING',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.7,
                              color: isPaid ? const Color(0xFF047857) : const Color(0xFFB45309),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Divider(height: 1, color: AppColors.border),
                ),

                // Billing & Metadata
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'BILLED TO',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textMuted,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      recipientName,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      recipientAddress,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        height: 1.35,
                      ),
                    ),
                    if (recipientPhone.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        recipientPhone,
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                    const SizedBox(height: 14),
                    const Text(
                      'DETAILS',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textMuted,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _metaRow('Date issued', dateIssued),
                    const SizedBox(height: 4),
                    _metaRow('Payment method', paymentMethod),
                    const SizedBox(height: 4),
                    _metaRow(
                      'Status',
                      isPaid ? 'Paid' : 'Pending',
                      valueColor: isPaid ? const Color(0xFF047857) : const Color(0xFFB45309),
                    ),
                  ],
                ),

                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Divider(height: 1, color: Color(0xFFF1F5F9)),
                ),

                // Items Table Header
                const Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: Text(
                        'ITEM',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textMuted,
                          letterSpacing: 0.7,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 34,
                      child: Text(
                        'QTY',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textMuted,
                          letterSpacing: 0.7,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 64,
                      child: Text(
                        'AMOUNT',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textMuted,
                          letterSpacing: 0.7,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Divider(height: 1, color: AppColors.border),

                // Items Rows
                ...items.map((raw) {
                  final item = raw is Map ? raw : {};
                  final qty = int.tryParse((item['qty'] ?? 1).toString()) ?? 1;
                  final price = double.tryParse((item['price'] ?? 0).toString()) ?? 0;
                  final thumb = normalizeImageUrl((item['image'] ?? '').toString());
                  final size = (item['size'] ?? '').toString();
                  final color = (item['color'] ?? '').toString();
                  final meta = [
                    if (size.isNotEmpty) 'Size: $size',
                    if (color.isNotEmpty && color.toLowerCase() != 'default') 'Color: $color',
                  ].join(' · ');

                  return Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: const BoxDecoration(
                      border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            width: 40,
                            height: 40,
                            color: AppColors.surfaceAlt,
                            child: thumb.isNotEmpty
                                ? Image.network(
                                    thumb,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) =>
                                        const Icon(Icons.shopping_bag_outlined, size: 16),
                                  )
                                : const Icon(Icons.shopping_bag_outlined, size: 16),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 5,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (item['name'] ?? '').toString(),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12.5,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              if (meta.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  meta,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                              Text(
                                '\$${price.toStringAsFixed(2)} each',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 34,
                          child: Text(
                            '$qty',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 64,
                          child: Text(
                            '\$${(price * qty).toStringAsFixed(2)}',
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),

                const SizedBox(height: 16),

                // Totals Breakdown
                _totalRow('Subtotal', '\$${subtotal.toStringAsFixed(2)}'),
                const SizedBox(height: 6),
                _totalRow(
                  'Shipping',
                  shippingFee <= 0 ? 'FREE' : '\$${shippingFee.toStringAsFixed(2)}',
                  valueColor: shippingFee <= 0 ? AppColors.success : AppColors.textPrimary,
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1, color: AppColors.border),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      '\$${total.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),
                const Center(
                  child: Text(
                    'Thank you for shopping with Next-Gen Streetwear.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AppColors.surface,
                      side: const BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Close',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 46,
                  child: ElevatedButton.icon(
                    onPressed: _exportingPdf ? null : _savePdfInvoice,
                    icon: _exportingPdf
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.download_rounded, size: 18),
                    label: Text(
                      _exportingPdf ? 'Generating...' : 'Save PDF Invoice',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4F46E5),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metaRow(String label, String value, {Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: valueColor ?? AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _totalRow(String label, String value, {Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: valueColor ?? AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}
