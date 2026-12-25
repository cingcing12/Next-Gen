import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/store_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import '../screens/product_detail_screen.dart';
import '../screens/checkout_screen.dart';

class ProductCard extends StatefulWidget {
  final Product product;
  const ProductCard({super.key, required this.product});

  @override
  State<ProductCard> createState() => _ProductCardState();
}

class _ProductCardState extends State<ProductCard> {
  String? _selectedColor;
  String? _selectedSize;

  @override
  void initState() {
    super.initState();
    _selectedColor = widget.product.displayColors.isNotEmpty
        ? widget.product.displayColors.first
        : null;
    _selectedSize = widget.product.sizes.isNotEmpty
        ? widget.product.sizes.first
        : null;
  }

  Color _colorFromName(String name) {
    final n = name.trim().toLowerCase();
    if (n.startsWith('#') && n.length >= 7) {
      final hex = int.tryParse(n.substring(1, 7), radix: 16);
      if (hex != null) return Color(0xFF000000 | hex);
    }
    const map = {
      'black': Color(0xFF0F172A),
      'white': Color(0xFFFFFFFF),
      'brown': Color(0xFF5C3A21),
      'beige': Color(0xFFD6C5B3),
      'cream': Color(0xFFF5F0E6),
      'gray': Color(0xFF64748B),
      'grey': Color(0xFF64748B),
      'navy': Color(0xFF1E3A8A),
      'blue': Color(0xFF2563EB),
      'red': Color(0xFFDC2626),
      'green': Color(0xFF16A34A),
      'olive': Color(0xFF556B2F),
      'pink': Color(0xFFEC4899),
      'purple': Color(0xFF7C3AED),
      'yellow': Color(0xFFEAB308),
    };
    return map[n] ?? const Color(0xFF94A3B8);
  }

  void _showSnack(String message, {bool isError = false}) {
    if (isError) {
      AppToast.error(context, message);
    } else {
      AppToast.success(context, message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<StoreProvider>();
    final auth = context.watch<AuthProvider>();
    final cart = context.read<CartProvider>();
    final isWishlisted = store.isWishlisted(widget.product.id);

    final stock = widget.product.resolveStock(color: _selectedColor, size: _selectedSize);
    final price = widget.product.discountedPrice(color: _selectedColor, size: _selectedSize);
    final basePrice = widget.product.resolvePrice(color: _selectedColor, size: _selectedSize);
    final imageUrl = widget.product.resolveImage(color: _selectedColor);
    final colors = widget.product.displayColors;
    final sizes = widget.product.sizes;

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ProductDetailScreen(product: widget.product)),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Product Image + Category Badge + Wishlist Heart
            AspectRatio(
              aspectRatio: 1.05,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    color: AppColors.surfaceAlt,
                    child: Image.network(
                      imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.image_not_supported_outlined,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                  if (widget.product.category.isNotEmpty)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          widget.product.category.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Material(
                      color: Colors.white.withValues(alpha: 0.94),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () async {
                          if (!auth.isAuthenticated) {
                            _showSnack('Please sign in to save items to wishlist.', isError: true);
                            return;
                          }
                          await store.toggleWishlist(widget.product, isAuthenticated: true);
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Icon(
                            isWishlisted ? Icons.favorite : Icons.favorite_border,
                            size: 15,
                            color: isWishlisted ? AppColors.danger : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Details (Matches Web ProductCard.vue)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Rating + In Stock Badge
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.star_rounded, size: 13, color: Colors.amber),
                            const SizedBox(width: 2),
                            Text(
                              '${widget.product.rating.toStringAsFixed(1)} (${widget.product.numReviews})',
                              style: const TextStyle(fontSize: 10, color: AppColors.textSecondary, fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: stock > 0 ? AppColors.successBg : AppColors.dangerBg,
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            stock > 0 ? 'In Stock' : 'Out of Stock',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: stock > 0 ? AppColors.success : AppColors.danger,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),

                    // Title
                    Text(
                      widget.product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),

                    if (widget.product.description.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        widget.product.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                      ),
                    ],

                    // Colors Swatches
                    if (colors.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Text(
                            'COLORS:',
                            style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w700, color: AppColors.textMuted),
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: colors.take(4).map((col) {
                                  final active = col == _selectedColor;
                                  final c = _colorFromName(col);
                                  final isLight = c.computeLuminance() > 0.7;
                                  return GestureDetector(
                                    onTap: () => setState(() => _selectedColor = col),
                                    child: Container(
                                      width: 17,
                                      height: 17,
                                      margin: const EdgeInsets.only(right: 4),
                                      decoration: BoxDecoration(
                                        color: c,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: active ? Theme.of(context).colorScheme.primary : AppColors.border,
                                          width: active ? 1.8 : 1,
                                        ),
                                      ),
                                      child: active
                                          ? Icon(
                                              Icons.check,
                                              size: 10,
                                              color: isLight ? Theme.of(context).colorScheme.primary : Colors.white,
                                            )
                                          : null,
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],

                    // Sizes Chips
                    if (sizes.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          const Text(
                            'SIZES:',
                            style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w700, color: AppColors.textMuted),
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: sizes.take(4).map((sz) {
                                  final active = sz == _selectedSize;
                                  return GestureDetector(
                                    onTap: () => setState(() => _selectedSize = sz),
                                    child: Container(
                                      margin: const EdgeInsets.only(right: 4),
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: active ? Theme.of(context).colorScheme.primary : AppColors.surfaceAlt,
                                        borderRadius: BorderRadius.circular(5),
                                        border: Border.all(
                                          color: active ? Theme.of(context).colorScheme.primary : AppColors.border,
                                        ),
                                      ),
                                      child: Text(
                                        sz,
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w700,
                                          color: active ? Theme.of(context).colorScheme.onPrimary : AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],

                    const Spacer(),
                    const Divider(height: 10, color: AppColors.border),

                    // Price Row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        const Text('Price', style: TextStyle(fontSize: 10, color: AppColors.textMuted, fontWeight: FontWeight.w500)),
                        Row(
                          children: [
                            if (widget.product.discount > 0) ...[
                              Text(
                                '\$${basePrice.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: AppColors.textMuted,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                              const SizedBox(width: 4),
                            ],
                            Text(
                              '\$${price.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),

                    // Add to Cart + Buy Now
                    if (stock <= 0)
                      SizedBox(
                        width: double.infinity,
                        height: 32,
                        child: ElevatedButton(
                          onPressed: null,
                          style: ElevatedButton.styleFrom(
                            padding: EdgeInsets.zero,
                            backgroundColor: AppColors.surfaceAlt,
                            disabledBackgroundColor: AppColors.surfaceAlt,
                            disabledForegroundColor: AppColors.textMuted,
                          ),
                          child: const Text('Out of Stock', style: TextStyle(fontSize: 11)),
                        ),
                      )
                    else
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 32,
                              child: OutlinedButton(
                                onPressed: () {
                                  try {
                                    final res = cart.addToCart(
                                      widget.product,
                                      qty: 1,
                                      size: _selectedSize,
                                      color: _selectedColor,
                                    );
                                    if (res.capped) {
                                      AppToast.warning(
                                        context,
                                        'Added ${res.addedQty} more (max stock of ${res.maxStock} reached)',
                                      );
                                    } else {
                                      _showSnack('Added to cart');
                                    }
                                  } catch (e) {
                                    AppToast.warning(context, e.toString());
                                  }
                                },
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 4),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
                                ),
                                child: const Text('Add', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: SizedBox(
                              height: 32,
                              child: ElevatedButton(
                                onPressed: () {
                                  try {
                                    cart.addToCart(
                                      widget.product,
                                      qty: 1,
                                      size: _selectedSize,
                                      color: _selectedColor,
                                      throwIfMaxed: false,
                                    );
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (_) => const CheckoutScreen()),
                                    );
                                  } catch (e) {
                                    _showSnack(e.toString(), isError: true);
                                  }
                                },
                                style: ElevatedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 4),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
                                ),
                                child: const Text('Buy Now', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
