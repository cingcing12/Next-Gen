import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/store_provider.dart';
import '../theme/app_theme.dart';
import 'checkout_screen.dart';

class ProductDetailScreen extends StatefulWidget {
  final Product product;
  const ProductDetailScreen({super.key, required this.product});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  String? _selectedColor;
  String? _selectedSize;
  int _quantity = 1;
  int _activeImageIndex = 0;
  double _reviewRating = 5;
  final _reviewCtrl = TextEditingController();
  bool _submittingReview = false;

  @override
  void dispose() {
    _reviewCtrl.dispose();
    super.dispose();
  }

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

  List<String> get _galleryImages {
    if (_selectedColor != null && widget.product.colorVariants.isNotEmpty) {
      final match = widget.product.colorVariants.where(
        (v) => v.color.toLowerCase() == _selectedColor!.toLowerCase(),
      );
      if (match.isNotEmpty && match.first.images.isNotEmpty) {
        return match.first.images;
      }
    }
    if (widget.product.images.isNotEmpty) return widget.product.images;
    return [widget.product.resolveImage()];
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppColors.danger : AppColors.primary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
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
    final images = _galleryImages;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.product.name,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            onPressed: () async {
              if (!auth.isAuthenticated) {
                _showSnack('Please sign in to save items to wishlist.', isError: true);
                return;
              }
              await store.toggleWishlist(widget.product, isAuthenticated: true);
            },
            icon: Icon(
              isWishlisted ? Icons.favorite : Icons.favorite_border,
              color: isWishlisted ? AppColors.danger : AppColors.textPrimary,
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image Gallery
            AspectRatio(
              aspectRatio: 1,
              child: Stack(
                children: [
                  PageView.builder(
                    itemCount: images.length,
                    onPageChanged: (i) => setState(() => _activeImageIndex = i),
                    itemBuilder: (_, i) => Container(
                      color: AppColors.surfaceAlt,
                      child: Image.network(
                        images[i],
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Icon(Icons.image_not_supported_outlined),
                      ),
                    ),
                  ),
                  if (images.length > 1)
                    Positioned(
                      bottom: 12,
                      left: 0,
                      right: 0,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(
                          images.length,
                          (i) => Container(
                            width: _activeImageIndex == i ? 18 : 6,
                            height: 6,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              color: _activeImageIndex == i ? AppColors.primary : Colors.white70,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (widget.product.category.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceAlt,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            widget.product.category.toUpperCase(),
                            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.8),
                          ),
                        ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: stock > 0 ? AppColors.successBg : AppColors.dangerBg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          stock > 0 ? 'In Stock ($stock)' : 'Out of Stock',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: stock > 0 ? AppColors.success : AppColors.danger,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  Text(
                    widget.product.name,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),

                  Row(
                    children: [
                      Text(
                        '\$${price.toStringAsFixed(2)}',
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                      ),
                      if (widget.product.discount > 0) ...[
                        const SizedBox(width: 8),
                        Text(
                          '\$${basePrice.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 15,
                            color: AppColors.textMuted,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                      ],
                      const Spacer(),
                      const Icon(Icons.star_rounded, size: 18, color: Colors.amber),
                      const SizedBox(width: 3),
                      Text(
                        '${widget.product.rating.toStringAsFixed(1)} (${widget.product.numReviews})',
                        style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                      ),
                    ],
                  ),

                  if (widget.product.description.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      widget.product.description,
                      style: const TextStyle(fontSize: 13.5, color: AppColors.textSecondary, height: 1.5),
                    ),
                  ],

                  // Colors
                  if (widget.product.displayColors.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Text(
                      'Color: ${_selectedColor ?? ''}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: widget.product.displayColors.map((col) {
                        final active = col == _selectedColor;
                        return ChoiceChip(
                          label: Text(col),
                          selected: active,
                          selectedColor: AppColors.primary,
                          labelStyle: TextStyle(
                            color: active ? Colors.white : AppColors.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          onSelected: (_) {
                            setState(() {
                              _selectedColor = col;
                              _activeImageIndex = 0;
                              _quantity = 1;
                            });
                          },
                        );
                      }).toList(),
                    ),
                  ],

                  // Sizes
                  if (widget.product.sizes.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      'Size: ${_selectedSize ?? ''}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: widget.product.sizes.map((sz) {
                        final active = sz == _selectedSize;
                        return ChoiceChip(
                          label: Text(sz),
                          selected: active,
                          selectedColor: AppColors.primary,
                          labelStyle: TextStyle(
                            color: active ? Colors.white : AppColors.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          onSelected: (_) {
                            setState(() {
                              _selectedSize = sz;
                              _quantity = 1;
                            });
                          },
                        );
                      }).toList(),
                    ),
                  ],

                  // Quantity + Actions
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: AppColors.border),
                          borderRadius: BorderRadius.circular(10),
                          color: AppColors.surface,
                        ),
                        child: Row(
                          children: [
                            IconButton(
                              onPressed: _quantity > 1 ? () => setState(() => _quantity--) : null,
                              icon: const Icon(Icons.remove, size: 18),
                            ),
                            Text('$_quantity', style: const TextStyle(fontWeight: FontWeight.w700)),
                            IconButton(
                              onPressed: _quantity < stock ? () => setState(() => _quantity++) : null,
                              icon: const Icon(Icons.add, size: 18),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: stock <= 0
                              ? null
                              : () {
                                  try {
                                    cart.addToCart(
                                      widget.product,
                                      qty: _quantity,
                                      size: _selectedSize,
                                      color: _selectedColor,
                                    );
                                    _showSnack('Added to cart');
                                  } catch (e) {
                                    _showSnack(e.toString(), isError: true);
                                  }
                                },
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          child: Text(stock <= 0 ? 'Out of Stock' : 'Add to Cart'),
                        ),
                      ),
                    ],
                  ),
                  if (stock > 0) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () {
                          try {
                            cart.addToCart(
                              widget.product,
                              qty: _quantity,
                              size: _selectedSize,
                              color: _selectedColor,
                            );
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const CheckoutScreen()),
                            );
                          } catch (e) {
                            _showSnack(e.toString(), isError: true);
                          }
                        },
                        style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 15)),
                        child: const Text('Buy Now'),
                      ),
                    ),
                  ],

                  // Write a Review + Customer Reviews
                  const SizedBox(height: 28),
                  const Divider(color: AppColors.border),
                  const SizedBox(height: 14),
                  Text(
                    'Customer Reviews (${widget.product.reviews.length})',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  if (auth.isAuthenticated)
                    Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Write a review', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          Row(
                            children: List.generate(5, (i) {
                              final star = i + 1;
                              return GestureDetector(
                                onTap: () => setState(() => _reviewRating = star.toDouble()),
                                child: Padding(
                                  padding: const EdgeInsets.only(right: 4),
                                  child: Icon(
                                    star <= _reviewRating ? Icons.star_rounded : Icons.star_outline_rounded,
                                    color: Colors.amber,
                                    size: 24,
                                  ),
                                ),
                              );
                            }),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _reviewCtrl,
                            maxLines: 2,
                            decoration: const InputDecoration(hintText: 'Share your thoughts on this item...'),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: _submittingReview
                                  ? null
                                  : () async {
                                      if (_reviewCtrl.text.trim().isEmpty) {
                                        _showSnack('Please write a comment.', isError: true);
                                        return;
                                      }
                                      setState(() => _submittingReview = true);
                                      try {
                                        await store.submitReview(
                                          widget.product.id,
                                          rating: _reviewRating,
                                          comment: _reviewCtrl.text,
                                        );
                                        _reviewCtrl.clear();
                                        _showSnack('Review submitted!');
                                      } catch (e) {
                                        _showSnack(e.toString(), isError: true);
                                      } finally {
                                        if (mounted) setState(() => _submittingReview = false);
                                      }
                                    },
                              child: Text(_submittingReview ? 'Submitting...' : 'Submit Review'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (widget.product.reviews.isNotEmpty) ...[
                    ...widget.product.reviews.map(
                      (rev) => Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(rev.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                Row(
                                  children: [
                                    const Icon(Icons.star_rounded, size: 15, color: Colors.amber),
                                    Text(rev.rating.toStringAsFixed(1), style: const TextStyle(fontSize: 12)),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(rev.comment, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                          ],
                        ),
                      ),
                    ),
                  ] else
                    const Text(
                      'No reviews yet. Be the first to review this item.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
